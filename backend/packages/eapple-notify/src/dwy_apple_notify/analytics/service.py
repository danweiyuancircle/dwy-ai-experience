"""北京时间发送边界驱动有界重查；网络任务不占用数据库事务。"""

import asyncio
import time
from collections.abc import Awaitable, Callable, Mapping
from datetime import UTC, date, datetime, timedelta
from decimal import Decimal
from typing import Literal
from uuid import uuid4
from zoneinfo import ZoneInfo

from dwyeapi.logger import get_logger
from pydantic import ValidationError

from .formatting import (
    _DAILY_ACQUISITION,
    _AppHistory,
    _bounded,
    _daily_report_parts,
    _DailyApp,
    _paid_lines,
    _pending_acquisition,
    apple_business_digest_content,
    combined_report_content,
    with_paid_user_summary,
)
from .models import AnalyticsApp, AnalyticsCollectionError, AnalyticsValue, AppleSalesTotals, PaidUserSummary
from .revenue import revenue_amounts, revenue_content, revenue_periods
from .storage import BUSINESS_SCOPE, REVENUE_SCOPE, WEEKLY_SCOPE

PaidUserSource = Callable[[str, date], Awaitable[PaidUserSummary | tuple[int, int] | None]]


class EAnalyticsMonitor:
    """只编排采集、同口径比较和原子 outbox，发送重试复用公共队列。"""

    def __init__(
        self, config, store, client, *, feedback=None, ratings=None, selected_apps=None, targets=None,
        paid_users: PaidUserSource | None = None,
    ):
        """评分回调按应用、周期、期末和发送时间读取，返回空字符串或待采集的 None。"""
        self.config, self.store, self.client, self.feedback = config, store, client, feedback
        self.ratings, self.selected_apps = ratings, selected_apps
        self.targets = targets
        self.paid_users = paid_users
        self._sales_gate = asyncio.Semaphore(2)

    async def _history_by_app(self, apps, end, sales_cache=None, deadline=None):
        async def read(app_id, app):
            if app.sales_history is not None:
                key = (app_id, end)
                if sales_cache is not None and key in sales_cache:
                    return sales_cache[key]
                # 包含排队时间，为 240 秒采集预算保留提交时间；试发也使用相同并发上限。
                until = asyncio.get_running_loop().time() + 120
                if deadline is not None:
                    until = min(until, deadline - 5)
                async def fetch(method, default, source):
                    if method is None:
                        return default
                    try:
                        # The Sales client needs to finalize completed categories at its own deadline.
                        async with asyncio.timeout_at(until + 1):
                            return await method(app_id, end, deadline=until)
                    except Exception:
                        get_logger(__name__).warning(
                            "Apple history unavailable source=%s app_id=%s end=%s", source, app_id, end,
                        )
                        return default

                acquisition_source = getattr(self.client, "collect_acquisition_totals_as_of", None)
                first_source = getattr(self.client, "collect_first_downloads_total", None)
                requested = tuple(_DAILY_ACQUISITION) if acquisition_source is not None else ()
                if not requested and first_source is not None:
                    requested = ("first_downloads",)
                missing = dict.fromkeys(requested)

                async def acquisition():
                    if acquisition_source is not None:
                        values = await fetch(acquisition_source, {}, "acquisition")
                        return {key: values.get(key) for key in requested}
                    if first_source is not None:
                        count = await fetch(first_source, None, "downloads")
                        return {"first_downloads": (end, count) if count is not None else None}
                    return None

                history = _AppHistory(AppleSalesTotals(), missing)
                try:
                    async with asyncio.timeout_at(until) as queue_budget, self._sales_gate:
                        queue_budget.reschedule(None)
                        sales_source = getattr(self.client, "collect_sales_totals", None)
                        sales, totals = await asyncio.gather(
                            fetch(sales_source, AppleSalesTotals(), "sales"), acquisition(),
                        )
                        history = _AppHistory(sales, totals)
                except TimeoutError:
                    get_logger(__name__).warning(
                        "Apple history queue timed out app_id=%s end=%s", app_id, end,
                    )
                if sales_cache is not None:
                    sales_cache[key] = history
                return history
            if self.paid_users is None:
                return _AppHistory()
            try:
                # 宿主统计独立限时，避免占满 Apple 采集的租约或阻塞其它应用。
                async with asyncio.timeout(5):
                    counts = await self.paid_users(app_id, end)
            except Exception:
                get_logger(__name__).warning(
                    "Apple analytics paid user source failed app_id=%s end=%s", app_id, end,
                )
                return _AppHistory()
            if counts is None:
                return _AppHistory()
            try:
                paid = counts if isinstance(counts, PaidUserSummary) else PaidUserSummary(current=counts)
                return _AppHistory(paid)
            except ValidationError:
                get_logger(__name__).warning(
                    "Apple analytics invalid paid user counts app_id=%s end=%s", app_id, end,
                )
                return _AppHistory()

        values = await asyncio.gather(*(read(app_id, app) for app_id, app in apps.items()))
        return dict(zip(apps, values, strict=True))

    async def _paid_user_summary(self, apps, end, sales_cache=None, deadline=None):
        values = await self._history_by_app(apps, end, sales_cache, deadline)
        return [
            line for app_id, app in apps.items()
            for line in self._period_history_lines(app, values[app_id], end)
        ]

    @staticmethod
    def _period_history_lines(app, history, end):
        lines = _paid_lines(history.paid, end, daily=False)
        if history.acquisition:
            for key, label in _DAILY_ACQUISITION.items():
                total = history.acquisition.get(key)
                if total is not None:
                    through, count = total
                    lines.append(f"累计{label}（截至 {through}，UTC）：{count} 次")
            if pending := _pending_acquisition(history.acquisition):
                lines.append(pending)
        return [f"{_bounded(app.name, 128)}｜{line}" for line in lines]

    async def run_once(self) -> int:
        """发送边界后运行现有经营报表及显式启用的收入报表。"""
        config = self.config
        await self.store.cleanup(config.issuer_id, config.retention_days)
        now = datetime.fromtimestamp(self.store.clock(), ZoneInfo(config.timezone))
        boundary = now.replace(hour=config.send_hour, minute=config.send_minute, second=0, microsecond=0)
        if now < boundary:
            return 0
        # Apple UTC 日报存在生成延迟，早间只读取发送日期前两天的数据。
        target = now.date() - timedelta(days=2)
        start = target - timedelta(days=6)
        next_poll = int((boundary + timedelta(days=1)).timestamp())
        completed = 0
        sales_cache = {}
        for app_id, application in config.apps.items():
            token = await self.store.claim(config.issuer_id, app_id, target)
            if token is None:
                continue
            run_id, started, day = uuid4().hex[:12], time.monotonic(), start
            logger = get_logger(__name__)
            logger.info(
                "Apple analytics collection started run_id=%s app_id=%s report_date=%s "
                "window_start=%s collection_timeout_seconds=240",
                run_id,
                app_id,
                target,
                start,
            )
            try:
                # 采集预算小于 300 秒租约，超时不能提交部分日期。
                async with asyncio.timeout(240) as budget:
                    snapshots = []
                    for index in range(7):
                        day = start + timedelta(days=index)
                        logger.info("Apple analytics day started run_id=%s day=%s", run_id, day)
                        snapshot = await self.client.collect(app_id, day)
                        if snapshot.app_id != app_id or snapshot.report_date != day:
                            raise ValueError("Analytics client returned a mismatched scope or date")
                        if self.feedback is not None:
                            try:
                                counts = await self.feedback(app_id, day)
                            except Exception:
                                # 可选评论源暂时失败不应阻断官方经营数据；取消仍向外传播。
                                counts = {}
                            if not isinstance(counts, dict):
                                counts = {}
                            metrics = dict(snapshot.metrics)
                            for key in ("review_count", "low_star_reviews"):
                                value = counts.get(key)
                                valid = type(value) is int and value >= 0
                                metrics[key] = AnalyticsValue(
                                    value=Decimal(value) if valid else None,
                                    status="available" if valid else "unavailable",
                                    source="App Store Reviews（UTC 创建日）",
                                )
                            snapshot = snapshot.model_copy(update={"metrics": metrics})
                        snapshots.append(snapshot)
                    messages = []
                    daily = self.ratings is None and application.daily_report_enabled
                    weekly = self.ratings is None and now.weekday() == 0
                    if daily or weekly:
                        history = (await self._history_by_app(
                            {app_id: application}, target, sales_cache, budget.when(),
                        ))[app_id]
                        week_ago = target - timedelta(days=7)
                        history_start = start - timedelta(days=7) if weekly else week_ago
                        historical = await self.store.load(
                            config.issuer_id, app_id, history_start, week_ago,
                        )
                        if daily:
                            prior = next((item for item in historical if item.report_date == week_ago), None)
                            row = _DailyApp(app_id, application.name, snapshots[-1], prior, history=history)
                            messages.append(("daily", target, target, _daily_report_parts(target, [row])))
                        if weekly:
                            parts = apple_business_digest_content(
                                application.name, snapshots, period="weekly", comparison=historical,
                            )
                            summary = self._period_history_lines(application, history, target)
                            parts = with_paid_user_summary(parts, summary, header_lines=3)
                            messages.append(("weekly", start, target, parts))
                    completed += int(
                        await self.store.complete(
                            config.issuer_id,
                            app_id,
                            token,
                            snapshots,
                            report_date=target,
                            messages=messages,
                            next_poll_at=next_poll,
                        )
                    )
                    logger.info(
                        "Apple analytics collection finished run_id=%s report_date=%s elapsed_ms=%d",
                        run_id,
                        target,
                        int((time.monotonic() - started) * 1000),
                    )
            except asyncio.CancelledError:
                logger.info(
                    "Apple analytics collection cancelled run_id=%s report_date=%s "
                    "current_day=%s elapsed_ms=%d",
                    run_id,
                    target,
                    day,
                    int((time.monotonic() - started) * 1000),
                )
                await self.store.release(config.issuer_id, app_id, token)
                raise
            except Exception as error:
                reason = "analytics_unexpected_error"
                if isinstance(error, AnalyticsCollectionError):
                    reason = error.code
                elif isinstance(error, TimeoutError):
                    reason = "analytics_collection_timeout"
                logger.error(
                    f"Apple analytics collection failed code=ANALYTICS_COLLECTION_FAILED reason={reason} "
                    f"run_id={run_id} report_date={target} failed_day={day} "
                    f"elapsed_ms={int((time.monotonic() - started) * 1000)}"
                )
                await self.store.fail(config.issuer_id, app_id, token, target, app_name=application.name)
        apps = config.apps
        targets = None
        if self.ratings is not None:
            selected = await self.selected_apps() if self.selected_apps is not None else apps
            apps = {app_id: app for app_id, app in apps.items() if app_id in selected}
            targets = await self.targets() if self.targets is not None else None
            if apps and targets != {}:
                daily_apps = {app_id: app for app_id, app in apps.items() if app.daily_report_enabled}
                if daily_apps:
                    await self._run_business(
                        now, boundary, target, next_poll, "daily", daily_apps, targets, sales_cache,
                    )
                if now.weekday() == 0:
                    await self._run_business(
                        now, boundary, target, next_poll, "weekly", apps, targets, sales_cache,
                    )
        if (config.revenue_reports_enabled or self.ratings is not None) and apps and targets != {}:
            await self._run_revenue(
                now.astimezone(UTC).date(), apps, targets=targets, sales_cache=sales_cache,
            )
        return completed

    async def business_report_parts(
        self, now: datetime, boundary: datetime, target: date, period: Literal["daily", "weekly"],
        apps: Mapping[str, AnalyticsApp], *, _sales_cache=None, _deadline=None,
    ) -> list[str] | None:
        """只读生成合并经营日报或周报。传入同一时区的当前时间与发送边界、UTC 期末及已筛选的应用。

        需安装评分回调；等待快照或评分时返回 None，空应用集合返回空列表。
        """
        if period not in ("daily", "weekly"):
            raise ValueError("Expected daily or weekly analytics report")
        if not apps:
            return []
        if self.ratings is None:
            raise ValueError("Combined analytics reports require a ratings source")
        issuer = self.config.issuer_id
        days = 7 if period == "weekly" else 1
        start = target - timedelta(days=days - 1)
        rows = []
        daily_rows = []
        week_ago = target - timedelta(days=7)
        history_start = week_ago if days == 1 else target - timedelta(days=13)
        for app_id, app in apps.items():
            historical = await self.store.load(issuer, app_id, history_start, target)
            snapshots = [item for item in historical if item.report_date >= start]
            if len(snapshots) < days and now < boundary + timedelta(minutes=15):
                return None
            rating = await self.ratings(app_id, period, target, now)
            if rating is None:
                return None
            if days == 1:
                prior = next((item for item in historical if item.report_date == week_ago), None)
                snap = snapshots[0] if snapshots else None
                daily_rows.append(_DailyApp(app_id, app.name, snap, prior, rating))
                continue
            business = "经营数据暂不可用"
            if len(snapshots) == days:
                previous_start = start - timedelta(days=days)
                previous = [
                    item for item in historical if previous_start <= item.report_date < start
                ]
                lines = apple_business_digest_content(
                    app.name, snapshots, period="weekly", comparison=previous, section_only=True,
                )
                business = " · ".join(lines)
            rows.append((app.name, business, rating))
        if days == 1:
            values = await self._history_by_app(apps, target, _sales_cache, _deadline)
            rows = [row._replace(history=values[row.app_id]) for row in daily_rows]
            return _daily_report_parts(target, rows)
        dates = f"{start} 至 {target}"
        header = f"**【Apple 经营周报】**\n经营数据：{dates}（UTC）"
        summary = await self._paid_user_summary(apps, target, _sales_cache, _deadline)
        parts = [combined_report_content(header, rows)]
        return with_paid_user_summary(parts, summary, header_lines=2)

    async def _run_business(self, now, boundary, target, next_poll, period, apps, targets, sales_cache):
        issuer = self.config.issuer_id
        weekly = period == "weekly"
        scope = WEEKLY_SCOPE if weekly else BUSINESS_SCOPE
        start = target - timedelta(days=6) if weekly else target
        token = await self.store.claim(issuer, scope, target)
        if token is None:
            return
        deadline = asyncio.get_running_loop().time() + 240
        try:
            messages = []
            covered = await self.store.legacy_business_apps(issuer, apps, period, start, target)
            apps = {app_id: app for app_id, app in apps.items() if app_id not in covered}
            if apps:
                parts = await self.business_report_parts(
                    now, boundary, target, period, apps, _sales_cache=sales_cache, _deadline=deadline,
                )
                if parts is None:
                    return
                messages.append((period, start, target, parts))
            await self.store.complete(
                issuer, scope, token, [], report_date=target, messages=messages,
                next_poll_at=next_poll, app_ids={period: list(apps)}, targets=targets,
            )
        finally:
            await self.store.release(issuer, scope, token)

    async def _run_revenue(self, today, apps=None, *, targets=None, sales_cache=None):
        config = self.config
        if apps is None:
            apps = config.apps
        issuer = config.issuer_id
        token = await self.store.claim(issuer, REVENUE_SCOPE, today)
        if token is None:
            return
        try:
            messages = []
            async with asyncio.timeout(240) as budget:
                for period, start, end, prior, due in revenue_periods(today):
                    if period == "weekly" and self.ratings is not None and not config.revenue_reports_enabled:
                        continue
                    if period == "monthly" and self.ratings is not None:
                        last_month_end = today.replace(day=1) - timedelta(days=1)
                        if end != last_month_end:
                            continue
                    if await self.store.revenue_queued(issuer, period, start, end):
                        continue
                    current = {
                        app_id: revenue_amounts(await self.client.collect_revenue(app_id, start, period))
                        for app_id in apps
                    }
                    # Apple 未为部分 App 提供数据时，先留两个额外统计日补齐，再明确展示缺项。
                    if any(value is None for value in current.values()) and today < due + timedelta(days=2):
                        continue
                    previous = {
                        app_id: revenue_amounts(await self.client.collect_revenue(app_id, prior, period))
                        if current[app_id] is not None else None
                        for app_id in apps
                    }
                    ratings = None
                    if period == "monthly" and self.ratings is not None:
                        now = datetime.fromtimestamp(self.store.clock(), ZoneInfo(config.timezone))
                        ratings = {app_id: await self.ratings(app_id, period, end, now) for app_id in apps}
                    parts = revenue_content(period, start, end, apps, current, previous, ratings=ratings)
                    messages.append(("revenue_" + period, start, end, parts))
                # 先采齐所有应发周期的经营数据，剩余租约预算用于可选销售历史。
                for index, (period, start, end, parts) in enumerate(messages):
                    summary = await self._paid_user_summary(apps, end, sales_cache, budget.when())
                    parts = with_paid_user_summary(parts, summary, header_lines=2)
                    messages[index] = (period, start, end, parts)
            included = {period: list(apps) for period, *_ in messages} if self.ratings is not None else None
            await self.store.complete(
                issuer, REVENUE_SCOPE, token, [], report_date=today, messages=messages, next_poll_at=0,
                app_ids=included, targets=targets,
            )
        finally:
            await self.store.release(issuer, REVENUE_SCOPE, token)

    async def run(self) -> None:
        """每分钟检查持久计划，失败或重启由数据库调度接续。"""
        while True:
            try:
                await self.run_once()
            except Exception:
                get_logger(__name__).error("Apple analytics monitor failed code=ANALYTICS_MONITOR_FAILED")
            await asyncio.sleep(60)
