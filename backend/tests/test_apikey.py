"""机器签名与密钥管理分别注册,授权主体由宿主提供。"""

import hashlib
import hmac
import time

from fakeredis.aioredis import FakeRedis
from fastapi import Depends, FastAPI
from httpx import ASGITransport, AsyncClient
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from dwyeapi.apikey import ApiKey, ApiKeyConfig, create_key_router, create_sdk_dependency
from dwyeapi.exceptions import register_exception_handlers


async def test_rotation_and_replay():
    engine = create_async_engine("sqlite+aiosqlite://")
    sessions = async_sessionmaker(engine, expire_on_commit=False)
    async with engine.begin() as conn:
        await conn.run_sync(ApiKey.__table__.create)

    async def get_db():
        async with sessions() as db:
            yield db

    async def resolve_user(user_id):
        return user_id if user_id == 42 else None

    app = FastAPI()
    register_exception_handlers(app)
    cfg = ApiKeyConfig(namespace="demo", daily_call_limit=1)
    async with FakeRedis() as redis:
        app.include_router(create_key_router(get_db=get_db, require_owner_id=lambda: 42, config=cfg), prefix="/keys")
        sdk = create_sdk_dependency(get_db=get_db, redis=redis, config=cfg, resolve_user=resolve_user)

        @app.get("/data")
        async def data(user: int = Depends(sdk)):
            return user

        async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as client:
            created = await client.post("/keys")
            assert "no-store" in created.headers["cache-control"]
            key = created.json()["data"]
            assert key["sign_secret"] not in (await client.get("/keys")).text
            assert (await client.post("/keys")).is_error

            async def request(nonce):
                stamp = str(int(time.time()))
                message = f"GET\n/data\na=1&b=2\n{stamp}\n{nonce}\n"
                signature = hmac.new(key["sign_secret"].encode(), message.encode(), hashlib.sha256).hexdigest()
                return await client.get(
                    "/data?b=2&a=1",
                    headers={
                        "X-Api-Key": key["access_key"],
                        "X-Timestamp": stamp,
                        "X-Nonce": nonce,
                        "X-Signature": signature,
                    },
                )

            assert (await request("one")).json() == 42
            assert (await request("one")).status_code == 401
            assert (await request("two")).status_code == 429
            replacement = (await client.post("/keys/reset")).json()["data"]
            assert (await request("three")).status_code == 401
            key = replacement
            assert (await client.delete("/keys")).status_code == 204
            assert (await request("four")).status_code == 401
            assert (await client.post("/keys/reset")).is_error
    await engine.dispose()
