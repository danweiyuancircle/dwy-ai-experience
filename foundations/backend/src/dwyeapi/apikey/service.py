"""SDK 密钥管理,重置不允许绕过已撤销状态。"""

import secrets

from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from dwyeapi.exceptions import BusinessError

from .models import ApiKey

ACCESS_KEY_PREFIX = "AK"
ACCESS_KEY_RANDOM_BYTES = 15  # 30 位 hex + "AK" = 32 位
SIGN_SECRET_BYTES = 32  # 64 位 hex


def _new_access_key() -> str:
    """生成 32 位 access_key,格式 AK + 30 位 hex。"""
    return ACCESS_KEY_PREFIX + secrets.token_hex(ACCESS_KEY_RANDOM_BYTES)


def _new_sign_secret() -> str:
    """生成 64 位 hex 签名密钥。"""
    return secrets.token_hex(SIGN_SECRET_BYTES)


class ApiKeyService:
    """API Key 管理。按 (user_id, client) 隔离 不同客户端。"""

    def __init__(self, db: AsyncSession) -> None:
        """初始化 ApiKeyService。

        Args:
            db (AsyncSession): 异步数据库会话。示例:``AsyncSession`` 由 ``get_db`` 注入。
        """
        self.db = db

    async def get_key(self, user_id: int, client: str) -> ApiKey | None:
        """按用户与客户端查询 API Key。

        Args:
            user_id (int): 用户内部自增 ID。取值范围 ``[1, 2^31-1]``。示例:``1001``。
            client (str): 客户端类型。由应用配置。示例:``"sdk"``。
        Returns:
            ApiKey | None: 对应行;不存在返回 None。
        """
        result = await self.db.execute(select(ApiKey).where(ApiKey.user_id == user_id, ApiKey.client == client))
        return result.scalar_one_or_none()

    async def create_key(self, user_id: int, client: str) -> ApiKey:
        """创建指定 client 的 API Key(每用户每 client 最多 1 行)。

        Args:
            user_id (int): 用户内部自增 ID。取值范围 ``[1, 2^31-1]``。示例:``1001``。
            client (str): 客户端类型。由应用配置。示例:``"sdk"``。
        Returns:
            ApiKey: 新建行(含完整 sign_secret,仅此次可返回给调用方)。
        Raises:
            BusinessError: 该 client 已有 Key。并发由 UNIQUE(user_id, client) 兜底,
                IntegrityError 由 dwyeapi 异常处理器转 422。
        """
        existing = await self.get_key(user_id, client)
        if existing:
            raise BusinessError("已有 API Key,请先重置再创建", "KEY_EXISTS")

        api_key = ApiKey(
            user_id=user_id,
            client=client,
            access_key=_new_access_key(),
            sign_secret=_new_sign_secret(),
        )
        self.db.add(api_key)
        try:
            await self.db.commit()
        except IntegrityError as exc:
            await self.db.rollback()
            if await self.get_key(user_id, client):
                raise BusinessError("已有 API Key", "KEY_EXISTS") from exc
            raise
        await self.db.refresh(api_key)

        return api_key

    async def reset_key(self, user_id: int, client: str) -> ApiKey:
        """重置指定 client 的 API Key(行锁 + 原地更新 access_key/sign_secret)。

        使用 SELECT ... FOR UPDATE 防止并发重置产生不一致。
        只 UPDATE 该 (user_id, client) 行,不保留旧密钥历史,不动其它 client。
        created_at 同步刷新为当前时间(走 DB 时钟):重置等于原地重新生成密钥材料。

        Args:
            user_id (int): 用户内部自增 ID。取值范围 ``[1, 2^31-1]``。示例:``1001``。
            client (str): 客户端类型。由应用配置。示例:``"sdk"``。
        Returns:
            ApiKey: 更新后的行(含新 sign_secret,仅此次返回调用方)。
        Raises:
            BusinessError: 该 client 尚未创建 API Key。
        """
        result = await self.db.execute(
            select(ApiKey).where(ApiKey.user_id == user_id, ApiKey.client == client).with_for_update()
        )
        key = result.scalar_one_or_none()
        if not key:
            raise BusinessError("尚未创建 API Key,请先创建", "KEY_NOT_FOUND")
        if key.revoked_at is not None:
            raise BusinessError("密钥已撤销", "KEY_REVOKED")
        key.last_used_ip = None
        key.access_key = _new_access_key()
        key.sign_secret = _new_sign_secret()
        key.created_at = func.now()
        key.last_used_at = None
        await self.db.commit()
        await self.db.refresh(key)
        return key
