"""把评论采集和持久投递安装到调用项目的 FastAPI 生命周期。"""

import asyncio
from contextlib import asynccontextmanager
from dataclasses import dataclass

from dwyeapi.notify.integration import configured_notifier

from .appearance import DEFAULT_APPEARANCE
from .client import EAppleReviewClient
from .delivery import ReviewDeliveryQueue
from .service import EReviewMonitor
from .storage import EReviewStore


@dataclass(frozen=True)
class ReviewRuntime:
    """公开显式运行组件，便于项目监控或手动执行一次同步。"""

    monitor: EReviewMonitor
    queue: ReviewDeliveryQueue


def install_review_monitor(
    app, config, sessions, tables, *, client=None, sender=None, notifier=None,
) -> ReviewRuntime:
    """只装配，不连接或迁移数据库；宿主可注入 sender 或保留应用展示的 notifier。

    外部注入客户端的关闭仍由宿主管理。
    """
    if hasattr(app.state, "dwy_review_monitor"):
        raise ValueError("Review monitor already installed")
    if notifier is None and sender is None:
        notifier = configured_notifier(config)
    if sender is None and notifier is None:
        raise ValueError("Review monitor requires notifications, legacy Discord destination or sender")
    owned_client = client is None
    collector = EAppleReviewClient(config) if owned_client else client
    store = EReviewStore(sessions, tables)
    monitor = EReviewMonitor(config, store, collector)
    queue = ReviewDeliveryQueue(
        sessions, tables.deliveries, sender, notifier=notifier, retention_days=config.retention_days,
        appearance=DEFAULT_APPEARANCE,
        allowed_scopes=config.apps,
    )
    runtime = ReviewRuntime(monitor, queue)
    previous_lifespan = app.router.lifespan_context

    @asynccontextmanager
    async def lifespan(application):
        """先停止后台任务，再让宿主释放引擎，最后关闭自有 HTTP 客户端。"""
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
    app.state.dwy_review_monitor = runtime
    return runtime
