"""Tests for dwyeapi.cache."""

import pytest
from fakeredis.aioredis import FakeRedis

import dwyeapi.cache as cache_mod
from dwyeapi.cache import close_redis, configure, get_redis


async def test_fixed_window_repairs_missing_expiry_without_extending_it():
    async with FakeRedis() as redis:
        await redis.set("counter", 7)
        assert await cache_mod.incr_with_ttl(redis, "counter", ttl_seconds=60) == 8
        assert await cache_mod.incr_with_ttl(redis, "counter", ttl_seconds=120) == 9
        assert 0 < await redis.ttl("counter") <= 60
        with pytest.raises(ValueError):
            await cache_mod.incr_with_ttl(redis, "counter", ttl_seconds=0)
        assert await redis.get("counter") == b"9"


class TestCacheConfiguration:
    @pytest.fixture(autouse=True)
    async def cleanup(self):
        yield
        cache_mod._redis_url = None
        cache_mod._redis = None

    async def test_get_redis_without_configure_raises(self):
        cache_mod._redis_url = None
        cache_mod._redis = None
        with pytest.raises(RuntimeError, match="not configured"):
            await get_redis()

    async def test_configure_sets_url(self):
        configure("redis://localhost:6379/15")
        assert cache_mod._redis_url == "redis://localhost:6379/15"

    async def test_close_redis_is_safe_when_not_connected(self):
        cache_mod._redis = None
        await close_redis()  # should not raise
