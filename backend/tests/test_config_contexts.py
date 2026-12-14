"""确认多应用共享进程、数据库连接池和 Redis 时保留各自的策略。"""

import pytest
from fakeredis.aioredis import FakeRedis
from pydantic import ValidationError

from dwyeapi.announcements import AnnouncementConfig
from dwyeapi.system_config import ConfigCache, ConfigCacheConfig, ConfigCenterConfig


async def test_namespaces_and_ttls():
    async with FakeRedis() as redis:
        first = ConfigCache(redis, ConfigCacheConfig(prefix="a", ttl_seconds=90))
        second = ConfigCache(redis, ConfigCacheConfig(prefix="b", ttl_seconds=900))
        await first.write_cached_config("limits", '{"max_active_returned":1}')
        await second.write_cached_config("limits", '{"max_active_returned":5}')
        assert 0 < await redis.ttl("a:sysconfig:limits") <= 90
        assert 90 < await redis.ttl("b:sysconfig:limits") <= 900
        await first.invalidate_cached_config("limits")
        assert await redis.get("a:sysconfig:limits") is None
        assert await redis.get("b:sysconfig:limits") == b'{"max_active_returned":5}'


@pytest.mark.parametrize(
    ("model", "values"),
    [
        (ConfigCacheConfig, {"prefix": " "}),
        (ConfigCacheConfig, {"prefix": "a", "ttl_seconds": 0}),
        (ConfigCenterConfig, {"ttl_seconds": 30}),
        (AnnouncementConfig, {"level_priority": ["info", "info", "warning"]}),
        (AnnouncementConfig, {"max_active_returned": 0}),
    ],
)
def test_reject_misplaced_or_invalid_options(model, values):
    with pytest.raises(ValidationError):
        model(**values)
