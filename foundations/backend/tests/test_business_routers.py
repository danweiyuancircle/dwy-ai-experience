"""通过宿主注入的数据库和管理员依赖验证独立路由。"""

from datetime import timedelta

import pytest
from fastapi import FastAPI, HTTPException
from httpx import ASGITransport, AsyncClient
from pydantic import BaseModel, Field
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from dwyeapi import dt
from dwyeapi.announcements import Announcement, create_admin_router, create_public_router
from dwyeapi.exceptions import register_exception_handlers
from dwyeapi.system_config import SystemConfigItem, create_config_router


class Limits(BaseModel):
    """应用独有的上限,数据库未配置该限制。"""

    limit: int = Field(le=8)


@pytest.fixture
async def host():
    engine = create_async_engine("sqlite+aiosqlite://")
    sessions = async_sessionmaker(engine, expire_on_commit=False)
    async with engine.begin() as conn:
        for model in (Announcement, SystemConfigItem):
            await conn.run_sync(model.__table__.create)
    async with sessions.begin() as db:
        db.add(
            SystemConfigItem(
                group_key="demo",
                group_title="示例",
                field_key="limit",
                label="上限",
                value_type="int",
                value=3,
                default_value=3,
                min_value=1,
            )
        )

    async def get_db():
        async with sessions() as db:
            yield db

    def admin():
        raise HTTPException(403)

    app = FastAPI()
    register_exception_handlers(app)
    app.include_router(create_config_router(get_db=get_db, require_admin=admin, groups={"demo": Limits}))
    app.include_router(create_admin_router(get_db=get_db, require_admin=admin))
    app.include_router(create_public_router(get_db=get_db))
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as client:
        assert (await client.get("/admin/system-config/groups")).status_code == 403
        assert (await client.get("/admin/announcements")).status_code == 403
        assert (await client.get("/announcements")).json()["data"] == []
        app.dependency_overrides[admin] = lambda: True
        yield client
    await engine.dispose()


async def test_config_atomic_update(host):
    url = "/admin/system-config/groups/demo"
    change = {"field_key": "limit", "value": 4}
    assert (await host.patch(url, json={"items": [change, change]})).is_error
    assert (await host.patch(url + "/fields/limit", json={"value": 9})).status_code == 422
    assert (await host.get(url)).json()["data"]["items"][0]["value"] == 3
    assert (await host.patch(url, json={"items": [change]})).json()["data"]["items"][0]["value"] == 4


async def test_announcement_visibility(host):
    now = dt.now()
    url = "/admin/announcements"
    body = dict(
        title="公告",
        content="内容",
        published_at=(now - timedelta(hours=1)).isoformat(),
        expired_at=(now + timedelta(hours=1)).isoformat(),
    )
    result = await host.post(url, json=body)
    item = url + "/" + result.json()["data"]["uuid"]
    assert (await host.get("/announcements")).json()["data"][0]["title"] == "公告"
    assert (await host.patch(item, json={"is_active": False})).is_success
    assert (await host.get("/announcements")).json()["data"] == []
    assert (await host.delete(item)).is_success
