"""运行时只关闭自有客户端，先停止任务再释放宿主数据库。"""

import asyncio
from contextlib import asynccontextmanager
from types import SimpleNamespace
from unittest.mock import AsyncMock

import pytest
from fastapi import FastAPI

from dwyeapi.notify.apple.analytics.runtime import install_analytics_monitor


@pytest.mark.parametrize("owned", [False, True])
async def test_lifespan_ownership_shutdown_order_and_public_state(monkeypatch, owned):
    import dwyeapi.notify.apple.analytics.runtime as module

    order, started = [], [asyncio.Event(), asyncio.Event()]

    async def worker(index):
        started[index].set()
        try:
            await asyncio.Event().wait()
        finally:
            order.append(f"stop-{index}")

    @asynccontextmanager
    async def host(app):
        yield
        order.append("dispose")

    client = SimpleNamespace(aclose=AsyncMock())
    monkeypatch.setattr(module, "EAppleAnalyticsClient", lambda config: client)
    monkeypatch.setattr(module, "EAnalyticsStore", lambda *a: object())
    monkeypatch.setattr(module, "EAnalyticsMonitor", lambda *a, **kw: SimpleNamespace(run=lambda: worker(0)))
    monkeypatch.setattr(
        module, "ESQLAlchemyDeliveryQueue", lambda *a, **kw: SimpleNamespace(run=lambda: worker(1))
    )
    app = FastAPI(lifespan=host)
    runtime = install_analytics_monitor(
        app,
        SimpleNamespace(
            discord_webhook_url=None, apps={"1234567890": object()}, issuer_id="issuer",
            focused_reports=False, revenue_reports_enabled=True,
        ),
        object(),
        SimpleNamespace(deliveries=object()),
        client=None if owned else client,
        sender=AsyncMock(),
    )
    assert app.state.dwy_analytics_monitor is runtime
    async with app.router.lifespan_context(app):
        await asyncio.wait_for(asyncio.gather(*(e.wait() for e in started)), 1)
    assert order[-1] == "dispose" and set(order[:2]) == {"stop-0", "stop-1"}
    assert client.aclose.await_count == int(owned)
    with pytest.raises(ValueError, match="already installed"):
        install_analytics_monitor(app, object(), object(), object())


def test_install_forwards_paid_users_to_monitor():
    source = AsyncMock(return_value=(1, 0))
    runtime = install_analytics_monitor(
        FastAPI(), SimpleNamespace(apps={"123": object()}, issuer_id="issuer", focused_reports=False, revenue_reports_enabled=False),
        object(), SimpleNamespace(deliveries=object()), client=object(),
        sender=AsyncMock(), paid_users=source,
    )
    assert runtime.monitor.paid_users is source


def test_install_requires_destination_before_creating_resources():
    with pytest.raises(ValueError, match="destination"):
        install_analytics_monitor(FastAPI(), SimpleNamespace(notifications=None, discord_webhook_url=None),
                                  object(), object())
