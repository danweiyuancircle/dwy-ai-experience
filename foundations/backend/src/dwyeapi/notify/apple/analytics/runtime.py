"""把独立经营采集和公共投递队列安装到宿主生命周期。"""

import asyncio
from contextlib import asynccontextmanager
from dataclasses import dataclass

from dwyeapi.notify.integration import configured_notifier
from dwyeapi.notify.sqlalchemy import ESQLAlchemyDeliveryQueue

from .appearance import DEFAULT_APPEARANCE
from .client import EAppleAnalyticsClient
from .service import EAnalyticsMonitor, PaidUserSource
from .storage import BUSINESS_SCOPE, REVENUE_SCOPE, WEEKLY_SCOPE, EAnalyticsStore


@dataclass(frozen=True)
class AnalyticsRuntime:
    """公开组件供宿主监控和手动执行；资源仍归宿主所有。"""

    monitor: EAnalyticsMonitor
    queue: ESQLAlchemyDeliveryQueue


class _AnalyticsDeliveryQueue(ESQLAlchemyDeliveryQueue):
    def __init__(self, *args, selected_apps=None, focused_reports=False, **kwargs):
        super().__init__(*args, **kwargs)
        self.selected_apps = selected_apps
        self.focused_reports = focused_reports

    async def _send(self, row):
        if self.focused_reports and row["event_type"] in {"analytics.weekly", "analytics.revenue_weekly"}:
            return dict(status="suppressed", payload={}, error_code=None)
        app_ids = row["payload"].get("app_ids")
        if app_ids is not None and self.selected_apps is not None:
            if not set(app_ids).issubset(await self.selected_apps()):
                return dict(status="suppressed", payload={}, error_code=None)
        return await super()._send(row)


def install_analytics_monitor(
    app, config, sessions, tables, *, client=None, sender=None, notifier=None,
    feedback=None, ratings=None, selected_apps=None, targets=None, paid_users: PaidUserSource | None = None,
) -> AnalyticsRuntime:
    """注入客户端归宿主。paid_users 按 App 与 UTC 期末提供 PaidUserSummary，兼容旧期末人数元组。"""
    if hasattr(app.state, "dwy_analytics_monitor"):
        raise ValueError("Analytics monitor already installed")
    if sender is None and notifier is None:
        notifier = configured_notifier(config)
    if sender is None and notifier is None:
        raise ValueError("Analytics monitor requires notifications, legacy Discord destination or sender")
    owned_client = client is None
    collector = EAppleAnalyticsClient(config) if owned_client else client
    store = EAnalyticsStore(sessions, tables)
    bind_history = getattr(collector, "bind_download_history", None)
    if bind_history is not None and tables.download_history is not None:
        bind_history(store)
    monitor = EAnalyticsMonitor(config, store, collector, feedback=feedback, ratings=ratings,
                               selected_apps=selected_apps, targets=targets, paid_users=paid_users)
    scopes = {f"{config.issuer_id}:{app_id}" for app_id in config.apps}
    if ratings is not None:
        scopes.update(f"{config.issuer_id}:{scope}" for scope in (BUSINESS_SCOPE, WEEKLY_SCOPE))
    if config.revenue_reports_enabled or ratings is not None:
        scopes.add(f"{config.issuer_id}:{REVENUE_SCOPE}")
    selection = {"selected_apps": selected_apps} if selected_apps is not None else {}
    if config.focused_reports:
        selection["focused_reports"] = True
    queue_type = _AnalyticsDeliveryQueue if selection else ESQLAlchemyDeliveryQueue
    queue = queue_type(
        sessions, tables.deliveries, sender, notifier=notifier, source="app_store_analytics",
        appearance=DEFAULT_APPEARANCE,
        allowed_scopes=scopes,
        **selection,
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
