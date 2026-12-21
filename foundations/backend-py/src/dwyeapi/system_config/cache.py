"""按宿主前缀隔离运行期配置缓存。"""

from typing import TypeVar

from pydantic import BaseModel, ConfigDict, Field, ValidationError
from redis.asyncio import Redis
from redis.exceptions import RedisError
from sqlalchemy.ext.asyncio import AsyncSession

from dwyeapi.logger import get_logger

from .models import load_group_values

logger = get_logger(__name__)

T = TypeVar("T", bound=BaseModel)


# 缓存 TTL(秒)。write-through SET 会刷新;仅当 SET 失败或 Redis 重启后靠 TTL 淘汰陈旧值。
class ConfigCacheConfig(BaseModel):
    """应用级缓存隔离与有效期,只声明一次。"""

    model_config = ConfigDict(extra="forbid", frozen=True)
    prefix: str = Field(pattern=r"^\S+$")
    ttl_seconds: int = Field(default=3600, gt=0, le=2147483647)


class ConfigCache:
    """每个应用使用独立前缀,Redis 连接由宿主管理。"""

    def __init__(self, redis: Redis, config: ConfigCacheConfig):
        self.redis = redis
        self.config = config

    def _key(self, name: str) -> str:
        return f"{self.config.prefix}:sysconfig:{name}"

    async def get_cached_config(self, config_name: str, model: type[T], *, db: AsyncSession, fallback: T) -> T:
        """读运行时可调参:缓存命中→回源→容错降级 fallback。

        Args:
            config_name (str): 配置 key。长度 ``[1, 128]``。示例:``"example.settings"``。
            model (type[T]): pydantic 模型类,用于反序列化与字段校验。
            db (AsyncSession): 数据库会话,缓存未命中时回源用。
            fallback (T): 表缺失 / 校验失败 / Redis 不可用时返回的代码内置默认实例。
        Returns:
            T: 已校验的配置模型实例;任一异常路径返回 fallback。
        """
        key = self._key(config_name)
        try:
            cached = await self.redis.get(key)
            if cached is not None:
                return model.model_validate_json(cached)
        except (RedisError, ValidationError) as e:
            logger.warning("读配置缓存失败 %s,回源读表:%s", config_name, type(e).__name__)

        data = await load_group_values(db, config_name)
        if data is None:
            logger.warning("system_config_items 缺少场景 '%s',降级使用内置默认值", config_name)
            return fallback
        try:
            cfg = model.model_validate(data)
        except ValidationError as e:
            logger.warning("配置 '%s' 校验失败,降级使用内置默认值:%s", config_name, e.error_count())
            return fallback

        try:
            # NX:只填空位。PATCH 已 write-through 时不得把本请求读到的旧行写回去。
            await self.redis.set(key, cfg.model_dump_json(), ex=self.config.ttl_seconds, nx=True)
        except RedisError as e:
            logger.warning("写配置缓存失败 %s(不影响本次返回):%s", config_name, e)
        return cfg

    async def write_cached_config(self, config_name: str, payload: str) -> None:
        """覆盖写入配置缓存(write-through)。仅 PATCH 成功后调用。

        失败向上抛 ``RedisError``,由调用方决定是否降级 DEL。不在这里吞异常:
        调用方必须知道 SET 失败,才能清掉旧缓存。

        Args:
            config_name (str): 配置 key。长度 ``[1, 128]``。示例:``"example.settings"``。
            payload (str): 已序列化的 JSON。长度 ``[2, 65536]``。示例:``{"engine":"example"}``。
        """
        await self.redis.set(self._key(config_name), payload, ex=self.config.ttl_seconds)

    async def invalidate_cached_config(self, config_name: str) -> None:
        """删除指定配置的缓存 key。

        PATCH SET 失败时的降级、测试、紧急清缓存。成功写穿路径不再调用。

        Args:
            config_name (str): 配置 key。长度 ``[1, 128]``。示例:``"example.settings"``。
        """
        try:
            await self.redis.delete(self._key(config_name))
        except RedisError as e:
            logger.warning("失效配置缓存失败 %s:%s", config_name, e)
