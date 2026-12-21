"""评分日报的显式资源装配与 FastAPI 生命周期。"""

import asyncio
import time
from collections.abc import Awaitable, Callable, Collection
from contextlib import asynccontextmanager
from dataclasses import dataclass

from dwyeapi.notify.integration import configured_notifier

from .appearance import DEFAULT_APPEARANCE
from .client import EAppleRatingClient
from .delivery import RatingDeliveryQueue
from .service import ERatingMonitor
from .storage import ERatingStore


@dataclass(frozen=True)
class RatingRuntime:
    """公开单次监控与持久队列入口，供宿主健康检查和离线执行。"""

    monitor: ERatingMonitor
    queue: RatingDeliveryQueue | None


def install_rating_monitor(
    app, config, sessions, tables, *,
    client=None, sender=None, notifier=None, clock=time.time, collect_only: bool = False,
    collect_only_app_ids: Callable[[], Awaitable[Collection[str]]] | None = None,
) -> RatingRuntime:
    """只装配，不迁移；宿主可注入 sender 或保留应用展示的 notifier。

    外部会话、HTTP 客户端和发送器均由宿主管理。
    collect_only_app_ids 在每日采集后返回本轮只保存快照的应用 ID。
    collect_only 为 True 时全局停用独立日报并跳过该回调。
    """
    if hasattr(app.state, "dwy_rating_monitor"):
        raise ValueError("Rating monitor already installed")
    if notifier is None and sender is None and not collect_only:
        notifier = configured_notifier(config)
    if not collect_only and sender is None and notifier is None:
        raise ValueError("Rating monitor requires notifications or sender")
    owned_client = client is None
    collector = EAppleRatingClient(config) if owned_client else client
    store = ERatingStore(sessions, tables, clock=clock, collect_only=collect_only)
    monitor = ERatingMonitor(
        config, store, collector, clock=clock,
        collect_only_app_ids=None if collect_only else collect_only_app_ids,
    )
    queue = RatingDeliveryQueue(
        sessions,
        tables.deliveries,
        sender,
        notifier=notifier,
        app_ids=config.apps,
        appearance=DEFAULT_APPEARANCE,
        clock=clock,
    ) if not collect_only else None
    runtime = RatingRuntime(monitor, queue)
    previous_lifespan = app.router.lifespan_context

    @asynccontextmanager
    async def lifespan(application):
        """先取消工作任务再释放宿主数据库，最后关闭库自建 HTTP 客户端。"""
        try:
            async with previous_lifespan(application) as state:
                async with asyncio.TaskGroup() as group:
                    tasks = [group.create_task(monitor.run())]
                    if queue is not None:
                        tasks.append(group.create_task(queue.run()))
                    try:
                        yield state
                    finally:
                        for task in tasks:
                            task.cancel()
        finally:
            if owned_client:
                await collector.aclose()

    app.router.lifespan_context = lifespan
    app.state.dwy_rating_monitor = runtime
    return runtime
