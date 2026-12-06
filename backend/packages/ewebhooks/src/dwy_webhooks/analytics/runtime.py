"""把独立经营采集和公共投递队列安装到宿主生命周期。"""

import asyncio
from contextlib import asynccontextmanager
from dataclasses import dataclass

from ..delivery import ESQLAlchemyDeliveryQueue
from ..notifications import configured_notifier
from .client import EAppleAnalyticsClient
from .service import EAnalyticsMonitor
from .storage import EAnalyticsStore


@dataclass(frozen=True)
class AnalyticsRuntime:
    """公开组件供宿主监控和手动执行；资源仍归宿主所有。"""

    monitor: EAnalyticsMonitor
    queue: ESQLAlchemyDeliveryQueue


def install_analytics_monitor(
    app, config, sessions, tables, *, client=None, sender=None, feedback=None
) -> AnalyticsRuntime:
    """不建表、不迁移；注入客户端不关闭，自有客户端在任务和宿主资源之后关闭。"""
    if hasattr(app.state, "dwy_analytics_monitor"):
        raise ValueError("Analytics monitor already installed")
    notifier = configured_notifier(config) if sender is None else None
    if sender is None and notifier is None:
        raise ValueError("Analytics monitor requires notifications, legacy Discord destination or sender")
    owned_client = client is None
    collector = EAppleAnalyticsClient(config) if owned_client else client
    store = EAnalyticsStore(sessions, tables)
    monitor = EAnalyticsMonitor(config, store, collector, feedback=feedback)
    queue = ESQLAlchemyDeliveryQueue(
        sessions, tables.deliveries, sender, notifier=notifier, source="app_store_analytics",
        allowed_scopes={f"{config.issuer_id}:{app_id}" for app_id in config.apps},
    )
    runtime = AnalyticsRuntime(monitor, queue)
    previous_lifespan = app.router.lifespan_context

    @asynccontextmanager
    async def lifespan(application):
        try:
            async with previous_lifespan(application) as state:
                async with asyncio.TaskGroup() as group:
                    tasks = [group.create_task(monitor.run()), group.create_task(queue.run())]
                    try:
                        yield state
                    finally:
                        for task in tasks:
                            task.cancel()
        finally:
            if owned_client:
                await collector.aclose()

    app.router.lifespan_context = lifespan
    app.state.dwy_analytics_monitor = runtime
    return runtime
