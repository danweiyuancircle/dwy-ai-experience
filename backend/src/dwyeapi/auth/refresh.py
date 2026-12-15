"""基于宿主 SQLAlchemy 会话表的滑动刷新，不改变访问令牌协议。"""

import secrets
from collections.abc import Callable
from datetime import datetime, timedelta
from typing import Generic, TypeVar
from uuid import uuid4

from pydantic import BaseModel, Field
from sqlalchemy import Select, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from .session_backend import _digest, _invalid

_User = TypeVar("_User")


class RefreshPolicy(BaseModel):
    """宿主可继承此配置，保留原环境变量的层级。"""

    refresh_idle_days: int = Field(default=30, ge=1, le=365)
    max_refresh_sessions: int = Field(default=20, ge=1, le=50)


class ERefreshSessions(Generic[_User]):
    """每请求使用独立事务，写操作自行提交。表字段见接入文档，生产数据库需支持行锁。

    active_user 按主键构造有效用户查询，clock 必须沿用宿主时间列的时区约定。
    """

    def __init__(
        self,
        db: AsyncSession,
        *,
        model: type,
        policy: RefreshPolicy,
        active_user: Callable[[int], Select[tuple[_User]]],
        clock: Callable[[], datetime],
    ) -> None:
        self.db = db
        self.model = model
        self.policy = policy
        self.active_user = active_user
        self.clock = clock

    async def _insert(self, user_id: int, family: str, client: str, ip: str | None, user_agent: str | None):
        raw = secrets.token_urlsafe(32)
        row = self.model(
            user_id=user_id,
            family_id=family,
            token_hash=_digest(raw),
            client=client,
            expires_at=self.clock() + timedelta(days=self.policy.refresh_idle_days),
            ip=ip[:45] if ip else None,
            user_agent=user_agent[:200] if user_agent else None,
        )
        self.db.add(row)
        await self.db.flush()
        return raw, row.id

    async def issue(self, user_id: int, *, client: str, ip: str | None, user_agent: str | None) -> str:
        """登录成功后签发独立会话，按账号串行执行以保证并发上限。"""
        if await self.db.scalar(self.active_user(user_id).with_for_update()) is None:
            raise _invalid()
        raw, _ = await self._insert(user_id, str(uuid4()), client, ip, user_agent)
        m = self.model
        now = self.clock()
        excess = (
            select(m.id)
            .where(m.user_id == user_id, m.revoked_at.is_(None), m.expires_at > now)
            .order_by(m.created_at.desc(), m.id.desc())
            .offset(self.policy.max_refresh_sessions)
        )
        await self.db.execute(update(m).where(m.id.in_(excess)).values(revoked_at=now))
        await self.db.commit()
        return raw

    async def rotate(
        self, raw: str, *, client: str, ip: str | None, user_agent: str | None
    ) -> tuple[str, _User]:
        """刷新凭据只用一次，重放时先提交整族撤销，再报告认证失败。"""
        m = self.model
        row = await self.db.scalar(select(m).where(m.token_hash == _digest(raw)).with_for_update())
        if row is None:
            raise _invalid()
        now = self.clock()
        user = await self.db.scalar(self.active_user(row.user_id)) if row.revoked_at is None else None
        if user is None:
            await self._revoke(m.family_id == row.family_id)
            raise _invalid()
        if row.expires_at <= now:
            raise _invalid()
        new_raw, row.replaced_by_id = await self._insert(row.user_id, row.family_id, client, ip, user_agent)
        row.revoked_at = now
        await self.db.commit()
        return new_raw, user

    async def _revoke(self, predicate) -> None:
        m = self.model
        await self.db.execute(
            update(m).where(predicate, m.revoked_at.is_(None)).values(revoked_at=self.clock())
        )
        await self.db.commit()

    async def revoke_raw(self, raw: str) -> None:
        """退出当前会话，重复退出不报错。"""
        await self._revoke(self.model.token_hash == _digest(raw))

    async def revoke_all_for_user(self, user_id: int) -> None:
        """改密后撤销用户所有刷新凭据。"""
        await self._revoke(self.model.user_id == user_id)
