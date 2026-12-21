"""邮箱认证共享能力；验证码、配额和凭据全部使用宿主事务。"""

import asyncio
import hashlib
import hmac
import re
import secrets
import time
from typing import Literal, Protocol
from uuid import UUID, uuid4

import anyio
from pydantic import BaseModel, ConfigDict, Field, SecretStr, field_validator
from sqlalchemy import delete, func, insert, select, update
from sqlalchemy.exc import IntegrityError

from .models import AuthError, TokenResponse, UserProfile
from .passwords import hash_password, verify_password

EmailCodePurpose = Literal["register", "password_reset", "email_update"]
EmailLanguage = Literal["zh", "en"]


def resolve_email_language(accept_language: str | None) -> EmailLanguage:
    """有效且未被 q=0 排除的中文范围选中文，其余与缺省一律英文。"""
    for language_range in (accept_language or "").split(","):
        match = re.fullmatch(
            r"zh(?:-[a-z0-9]{1,8})*(?:\s*;\s*q=(0(?:\.[0-9]{0,3})?|1(?:\.0{0,3})?))?",
            language_range.strip().lower(),
        )
        if match and (match[1] is None or float(match[1]) > 0):
            return "zh"
    return "en"


def normalize_email(email: str) -> str:
    """身份规范仅 strip/lower；不折叠 Gmail 别名，避免改变用户明确输入的账号。"""
    value = email.strip().lower()
    if len(value) > 254 or not re.fullmatch(r"[^\s@<>]+@[^\s@<>.]+(?:\.[^\s@<>.]+)+", value):
        raise AuthError("EMAIL_INVALID", "邮箱格式无效", 422)
    return value


class EmailCodeSender(Protocol):
    """邮件传输边界；返回False代表未交付，不应记录验证码到日志。"""

    async def send(
        self, email: str, code: str, purpose: EmailCodePurpose, *, language: EmailLanguage = "en"
    ) -> bool: ...


class EEmailCodeSender:
    """适配EAPI邮件通道，只使用公开传输接口，不调用Redis发码/验码接口。"""

    def __init__(self, provider):
        self.provider = provider

    async def send(
        self, email: str, code: str, purpose: EmailCodePurpose, *, language: EmailLanguage = "en"
    ) -> bool:
        """用途隔离交给认证事务；品牌模板与TTL由宿主装配一致。"""
        return await self.provider.send_verification_code(email, code, language=language)


class _Policy(BaseModel):
    model_config = ConfigDict(frozen=True, extra="forbid", hide_input_in_errors=True)


class PasswordPolicy(_Policy):
    """新密码强度由应用指定。bcrypt 的输入上限不能由应用放宽。"""

    min_length: int = Field(default=15, ge=8, le=72)
    min_classes: int = Field(default=0, ge=0, le=4)

    def matches_existing(self, password: str, hashed: str) -> bool:
        """存量 bcrypt 登录与敏感操作共用。只检查协议输入边界，不应用新密码强度。"""
        try:
            self.validate_password(password, new=False)
        except AuthError:
            return False
        return verify_password(password, hashed)

    def validate_password(self, password: str, *, new: bool) -> str:
        """既有密码只校验长度边界,不按新密码规则拒绝登录。"""
        if not password or len(password.encode("utf-8")) > 72:
            raise AuthError("PASSWORD_INVALID", "密码不能为空且 UTF-8 编码不得超过 72 字节", 422)
        if new and len(password) < self.min_length:
            raise AuthError("PASSWORD_INVALID", f"密码需至少{self.min_length}个字符", 422)
        if new and self.min_classes:
            classes = (r"[A-Z]", r"[a-z]", r"[0-9]", r"[^A-Za-z0-9]")
            if sum(bool(re.search(pattern, password)) for pattern in classes) < self.min_classes:
                raise AuthError("PASSWORD_INVALID", f"密码需包含至少 {self.min_classes} 类字符", 422)
        return password


class EmailAuthConfig(_Policy):
    """邮件验证码的密钥与有效期,由应用注入。"""

    challenge_secret: SecretStr = Field(repr=False)
    code_ttl: int = Field(default=300, ge=60)
    resend_after: int = Field(default=60, ge=1)
    max_attempts: int = Field(default=5, ge=1)

    @field_validator("challenge_secret")
    @classmethod
    def validate_secret(cls, value: SecretStr) -> SecretStr:
        """按编码字节数校验,不回显输入。"""
        if len(value.get_secret_value().encode()) < 32:
            raise ValueError("Invalid email authentication configuration")
        return value


class AuthLimits(_Policy):
    """按应用限制认证流量。发码按小时计,其他计数使用 window_seconds。"""

    send_ip: int = Field(default=50, ge=1)
    send_global: int = Field(default=1000, ge=1)
    send_email: int = Field(default=10, ge=1)
    window_seconds: int = Field(default=900, ge=1)
    verify_ip: int = Field(default=100, ge=1)
    verify_email: int = Field(default=20, ge=1)
    login_ip: int = Field(default=100, ge=1)
    login_email: int = Field(default=10, ge=1)
    login_identity: int = Field(default=20, ge=1)
    admission_ip: int = Field(default=100, ge=1)
    external_ip: int = Field(default=100, ge=1)
    sensitive_password: int = Field(default=20, ge=1)
    password_workers: int = Field(default=4, ge=1)
    password_inflight: int = Field(default=32, ge=1)


class SessionPolicy(_Policy):
    """会话续期与重放记录保留时长独立于邮件验证码。"""

    refresh_ttl: int = Field(default=30 * 86400, ge=900)
    rolling_refresh: bool = False
    replay_retention: int = Field(default=30 * 86400, ge=900)


class EmailCodeChallenge(BaseModel):
    challenge_id: UUID
    expires_in: int
    resend_after: int
    code_length: Literal[6] = 6


class EmailAuthMixin:
    """EAuthService内部组合；保持Google接口和数据库所有权不变。"""

    def _require_email(self):
        if self.email_sender is None or self.email_config is None:
            raise AuthError("EMAIL_NOT_CONFIGURED", "邮箱认证尚未配置", 503)

    def _code_digest(self, challenge_id, email, purpose, code):
        value = "\0".join((self.app_id, str(challenge_id), email, purpose, code))
        return hmac.new(
            self.email_config.challenge_secret.get_secret_value().encode(), value.encode(), hashlib.sha256
        ).hexdigest()

    async def _rate(self, action, key, limit, window):
        t, now = self.tables.auth_rate_limits, int(time.time())
        digest = hashlib.sha256(f"{action}\0{key}".encode()).hexdigest()
        async with self.sessions() as db, db.begin():
            if db.bind.dialect.name == "postgresql":
                from sqlalchemy.dialects.postgresql import insert as upsert
            else:
                from sqlalchemy.dialects.sqlite import insert as upsert
            await db.execute(delete(t).where(t.c.app_id == self.app_id, t.c.expires_at <= now))
            statement = upsert(t).values(app_id=self.app_id, key=digest, count=1, expires_at=now + window)
            result = await db.execute(
                statement.on_conflict_do_update(
                    index_elements=[t.c.app_id, t.c.key],
                    set_={"count": t.c.count + 1},
                    where=t.c.count < limit,
                )
            )
            allowed = result.rowcount == 1
            deadline = (
                await db.scalar(select(t.c.expires_at).where(t.c.app_id == self.app_id, t.c.key == digest))
                if allowed
                else None
            )
        if not allowed:
            raise AuthError("EMAIL_RATE_LIMITED", "操作过于频繁，请稍后重试", 429)
        return deadline

    async def _password_work(self, function, *args):
        # 线程池任务和等待队列都有上限；取消请求不提前释放仍运行的bcrypt并发槽。
        if self._password_inflight >= self.limits.password_inflight:
            raise AuthError("EMAIL_RATE_LIMITED", "操作过于频繁，请稍后重试", 429)
        self._password_inflight += 1
        task = asyncio.create_task(anyio.to_thread.run_sync(function, *args, limiter=self._password_limiter))
        self._password_tasks.add(task)

        def completed(done):
            self._password_inflight -= 1
            self._password_tasks.discard(done)
            if not done.cancelled():
                done.exception()

        task.add_done_callback(completed)
        return await asyncio.shield(task)

    async def send_email_code(
        self,
        email: str,
        purpose: EmailCodePurpose,
        *,
        remote_key: str = "local",
        language: EmailLanguage = "en",
    ):
        """预占发送预算；成功交付才激活challenge，新码使同用途旧码失效。"""
        if purpose not in ("register", "password_reset"):
            raise AuthError("EMAIL_PURPOSE_INVALID", "验证码用途无效", 422)
        return await self._send_email_code(email, purpose, remote_key=remote_key, language=language)

    async def _send_email_code(self, email, purpose, *, remote_key, language, binding=None):
        """仅 runtime 的重新认证入口可附带邮箱变更绑定，公开发码入口不能创建该用途。"""
        self._require_email()
        email = normalize_email(email)
        await self._rate("send-ip", remote_key, self.limits.send_ip, 3600)
        await self._rate("send-global", "app", self.limits.send_global, 3600)
        resend_at = await self._rate("send-cooldown:" + purpose, email, 1, self.email_config.resend_after)
        await self._rate("send-hour:" + purpose, email, self.limits.send_email, 3600)
        t, now, challenge_id = self.tables.email_challenges, int(time.time()), uuid4()
        code = f"{secrets.randbelow(1000000):06d}"
        expires_at = now + self.email_config.code_ttl
        async with self.sessions() as db, db.begin():
            await db.execute(delete(t).where(t.c.app_id == self.app_id, t.c.expires_at <= now))
            await db.execute(
                insert(t).values(
                    app_id=self.app_id,
                    id=str(challenge_id),
                    email=email,
                    purpose=purpose,
                    code_hash=self._code_digest(challenge_id, email, purpose, code),
                    expires_at=expires_at,
                    attempts=0,
                    **(binding or {}),
                )
            )
        try:
            delivered = await self.email_sender.send(email, code, purpose, language=language)
        except Exception:
            # 第三方异常可能含请求/密钥；只在HTTP边界返回固定消息。
            delivered = False
        delivered_at = int(time.time())
        async with self.sessions() as db, db.begin():
            if delivered and delivered_at < expires_at:
                activated = await db.execute(
                    update(t)
                    .where(
                        t.c.app_id == self.app_id,
                        t.c.id == str(challenge_id),
                        t.c.consumed_at.is_(None),
                        t.c.expires_at > delivered_at,
                    )
                    .values(delivered_at=delivered_at)
                )
                delivered = activated.rowcount == 1
            else:
                delivered = False
            if delivered:
                await db.execute(
                    update(t)
                    .where(
                        t.c.app_id == self.app_id,
                        t.c.email == email,
                        t.c.purpose == purpose,
                        *((t.c.subject == binding["subject"],) if binding else ()),
                        t.c.id != str(challenge_id),
                        t.c.consumed_at.is_(None),
                    )
                    .values(consumed_at=delivered_at)
                )
            else:
                await db.execute(delete(t).where(t.c.app_id == self.app_id, t.c.id == str(challenge_id)))
        response_at = int(time.time())
        if delivered and response_at >= expires_at:
            async with self.sessions() as db, db.begin():
                await db.execute(delete(t).where(t.c.app_id == self.app_id, t.c.id == str(challenge_id)))
            delivered = False
        if not delivered:
            raise AuthError("EMAIL_DELIVERY_FAILED", "验证码发送失败，请稍后重试", 503)
        return EmailCodeChallenge(
            challenge_id=challenge_id,
            expires_in=expires_at - response_at,
            resend_after=max(0, resend_at - response_at),
        )

    async def _code_attempt(self, email, purpose, code, challenge_id, remote_key):
        await self._rate("verify-ip", remote_key, self.limits.verify_ip, self.limits.window_seconds)
        await self._rate(
            "verify-email:" + purpose, email, self.limits.verify_email, self.limits.window_seconds
        )
        t, now = self.tables.email_challenges, int(time.time())
        # 失败计数独立提交，业务事务回滚不能恢复试错预算。
        async with self.sessions() as db, db.begin():
            row = (
                await db.execute(
                    update(t)
                    .where(
                        t.c.app_id == self.app_id,
                        t.c.id == str(challenge_id),
                        t.c.email == email,
                        t.c.purpose == purpose,
                        t.c.delivered_at.is_not(None),
                        t.c.consumed_at.is_(None),
                        t.c.expires_at > now,
                        t.c.attempts < self.email_config.max_attempts,
                    )
                    .values(attempts=t.c.attempts + 1)
                    .returning(t.c.code_hash)
                )
            ).scalar_one_or_none()
        if row is None or not hmac.compare_digest(row, self._code_digest(challenge_id, email, purpose, code)):
            raise AuthError("EMAIL_CODE_INVALID", "验证码无效或已过期", 400)

    async def _consume_code(self, db, email, purpose, code, challenge_id):
        t, now = self.tables.email_challenges, int(time.time())
        result = await db.execute(
            update(t)
            .where(
                t.c.app_id == self.app_id,
                t.c.id == str(challenge_id),
                t.c.email == email,
                t.c.purpose == purpose,
                t.c.code_hash == self._code_digest(challenge_id, email, purpose, code),
                t.c.consumed_at.is_(None),
                t.c.delivered_at.is_not(None),
                t.c.expires_at > now,
                t.c.attempts <= self.email_config.max_attempts,
            )
            .values(consumed_at=now)
        )
        if result.rowcount != 1:
            raise AuthError("EMAIL_CODE_INVALID", "验证码无效或已过期", 400)

    async def _email_session(self, db, user, device_id):
        from .service import _digest, _tokens

        now, s = int(time.time()), self.tables.sessions
        await self._prune_expired(db, user["id"], now)
        count = await db.scalar(
            select(func.count())
            .select_from(s)
            .where(s.c.app_id == self.app_id, s.c.user_id == user["id"], s.c.refresh_expires_at > now)
        )
        if count >= self.MAX_UNEXPIRED_SESSIONS:
            raise AuthError("SESSION_QUOTA_EXCEEDED", "会话配额已满，请等待现有会话到期", 429)
        access, refresh = _tokens()
        await db.execute(
            insert(s).values(
                app_id=self.app_id,
                id=str(uuid4()),
                user_id=user["id"],
                device_id=str(device_id),
                access_hash=_digest(access),
                refresh_hash=_digest(refresh),
                access_expires_at=now + 900,
                refresh_expires_at=now + self.session_policy.refresh_ttl,
                created_at=now,
            )
        )
        return TokenResponse(
            access_token=access,
            refresh_token=refresh,
            user=UserProfile(id=UUID(user["id"]), email=user["email"], display_name=user["display_name"]),
        )

    async def register_email(self, email, password, code, challenge_id, device_id, *, remote_key="local"):
        """成功核销与建号/会话同事务；不关联已有Google账户。"""
        self._require_email()
        email = normalize_email(email)
        self.password_policy.validate_password(password, new=True)
        await self._code_attempt(email, "register", code, challenge_id, remote_key)
        password_hash = await self._password_work(hash_password, password)
        u, c, now, user_id = (
            self.tables.users,
            self.tables.password_credentials,
            int(time.time()),
            str(uuid4()),
        )
        try:
            async with self.sessions() as db, db.begin():
                await self._consume_code(db, email, "register", code, challenge_id)
                await db.execute(
                    insert(u).values(
                        app_id=self.app_id, id=user_id, email=email, disabled=False, created_at=now
                    )
                )
                await db.execute(
                    insert(c).values(
                        app_id=self.app_id,
                        email=email,
                        user_id=user_id,
                        password_hash=password_hash,
                        updated_at=now,
                    )
                )
                return await self._email_session(
                    db, {"id": user_id, "email": email, "display_name": None}, device_id
                )
        except IntegrityError:
            raise AuthError("EMAIL_ALREADY_REGISTERED", "邮箱已注册，请登录或找回密码", 409) from None

    async def login_email(self, email, password, device_id, *, remote_key="local"):
        """密码比较在线程执行，提交前锁账户并重查散列，阻止重置密码前旧请求登录。"""
        self._require_email()
        email = normalize_email(email)
        self.password_policy.validate_password(password, new=False)
        await self._rate("login-ip", remote_key, self.limits.login_ip, self.limits.window_seconds)
        await self._rate("login-email", email, self.limits.login_email, self.limits.window_seconds)
        c, u = self.tables.password_credentials, self.tables.users
        async with self.sessions() as db:
            credential = (
                (await db.execute(select(c).where(c.c.app_id == self.app_id, c.c.email == email)))
                .mappings()
                .one_or_none()
            )
        # 不存在用户也执行等成本bcrypt，避免廉价的时序账号枚举。
        hashed = credential["password_hash"] if credential else self._dummy_password_hash
        valid = await self._password_work(verify_password, password, hashed)
        if credential is None or not valid:
            raise AuthError("CREDENTIALS_INVALID", "邮箱或密码错误", 401)
        async with self.sessions() as db, db.begin():
            await self.require_active_account(db, credential["user_id"])
            user = (
                (
                    await db.execute(
                        select(u).where(u.c.app_id == self.app_id, u.c.id == credential["user_id"])
                    )
                )
                .mappings()
                .one()
            )
            current = await db.scalar(
                select(c.c.password_hash).where(c.c.app_id == self.app_id, c.c.email == email)
            )
            if current != hashed:
                raise AuthError("CREDENTIALS_INVALID", "邮箱或密码错误", 401)
            return await self._email_session(db, user, device_id)

    async def reset_password(self, email, password, code, challenge_id, *, remote_key="local"):
        """核销、密码更新和撤销旧family同事务；不自动建立新会话。"""
        self._require_email()
        email = normalize_email(email)
        self.password_policy.validate_password(password, new=True)
        await self._code_attempt(email, "password_reset", code, challenge_id, remote_key)
        hashed = await self._password_work(hash_password, password)
        c, s, now = self.tables.password_credentials, self.tables.sessions, int(time.time())
        async with self.sessions() as db, db.begin():
            owner = await db.scalar(select(c.c.user_id).where(c.c.app_id == self.app_id, c.c.email == email))
            if owner is None:
                raise AuthError("EMAIL_CODE_INVALID", "验证码无效或已过期", 400)
            await self.require_active_account(db, owner)
            await self._consume_code(db, email, "password_reset", code, challenge_id)
            await db.execute(
                update(c)
                .where(c.c.app_id == self.app_id, c.c.email == email)
                .values(password_hash=hashed, updated_at=now)
            )
            await db.execute(
                update(s).where(s.c.app_id == self.app_id, s.c.user_id == owner).values(revoked_at=now)
            )
        return {"status": "completed"}
