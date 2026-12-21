"""北京时间发送边界、七天重查、周报和取消的编排验收。"""

import asyncio
from datetime import date, datetime, timedelta
from types import SimpleNamespace
from unittest.mock import AsyncMock
from zoneinfo import ZoneInfo

import pytest

from dwyeapi.notify.apple.analytics import AppleSalesTotals, PaidUserSummary, SalesHistoryConfig
from dwyeapi.notify.apple.analytics.models import (
    AnalyticsApp,
    AnalyticsCollectionError,
    AnalyticsValue,
    AppleBusinessSnapshot,
)
from dwyeapi.notify.apple.analytics.service import EAnalyticsMonitor


def monitor(day="2026-10-26T08:30:00"):
    now = datetime.fromisoformat(day).replace(tzinfo=ZoneInfo("Asia/Shanghai")).timestamp()
    store = SimpleNamespace(
        clock=lambda: now,
        cleanup=AsyncMock(),
        claim=AsyncMock(return_value="lease"),
        load=AsyncMock(return_value=[]),
        complete=AsyncMock(return_value=True),
        release=AsyncMock(),
        fail=AsyncMock(),
    )
    client = SimpleNamespace(
        collect=AsyncMock(
            side_effect=lambda app, day: AppleBusinessSnapshot(app_id=app, report_date=day, metrics={})
        )
    )
    config = SimpleNamespace(
        apps={"123": AnalyticsApp(name="工具")},
        issuer_id="issuer",
        timezone="Asia/Shanghai",
        send_hour=8,
        send_minute=30,
        retention_days=400,
        focused_reports=False, revenue_reports_enabled=False,
    )
    return EAnalyticsMonitor(config, store, client), store, client


@pytest.mark.parametrize("value", [(3, 2), (0, 0), None, (-1, 2), (True, 0), RuntimeError("private")])
async def test_single_app_digest_reads_paid_users_at_period_end_without_blocking(value):
    worker, store, _ = monitor()
    worker.paid_users = AsyncMock(side_effect=value if isinstance(value, Exception) else None,
                                  return_value=value)
    assert await worker.run_once() == 1
    worker.paid_users.assert_awaited_once_with("123", date(2026, 10, 24))
    for report in store.complete.call_args.kwargs["messages"]:
        parts = report.parts
        if value in ((3, 2), (0, 0)):
            expected = f"期末付费用户（已记录 Apple 账号）：{sum(value)}"
            assert expected + f"（买断 {value[0]}，仅订阅 {value[1]}）" in parts[0]
            assert "本期暂无可展示的数据" not in parts[0]
        else:
            assert "期末付费用户" not in parts[0]


@pytest.mark.parametrize(
    ("counts", "detail"), [((0, None), "买断 0"), ((3, 4), "买断 3，订阅 4"), ((None, None), None)],
)
async def test_daily_and_weekly_show_only_known_cumulative_categories(counts, detail):
    worker, store, _ = monitor()
    worker.paid_users = AsyncMock(return_value=PaidUserSummary(cumulative=counts))
    await worker.run_once()
    for report in store.complete.call_args.kwargs["messages"]:
        parts = report.parts
        assert "期末付费用户" not in parts[0]
        rows = [line for line in parts[0].splitlines() if "累计付费用户" in line]
        assert rows == ([f"累计付费用户（已记录 Apple 账号）：{detail}"] if detail else [])


async def test_official_sales_deadline_preserves_partial_result_and_limits_queue():
    worker, _, client = monitor()
    apps = {"123": AnalyticsApp(name="工具", sales_history=SalesHistoryConfig(
        start_date=date(2026, 10, 1), buyout_product_ids=("lifetime",),
    ))}
    end = date(2026, 10, 24)
    deadline = asyncio.get_running_loop().time() + 5.025

    async def sales(app_id, end, *, deadline):
        try:
            async with asyncio.timeout_at(deadline):
                await asyncio.Event().wait()
        except TimeoutError:
            return AppleSalesTotals(buyout_units=3)

    client.collect_sales_totals = AsyncMock(side_effect=sales)
    history = await worker._history_by_app(apps, end, deadline=deadline)
    assert history["123"].paid == AppleSalesTotals(buyout_units=3)
    client.collect_sales_totals.assert_awaited_once_with("123", end, deadline=deadline - 5)
    async with worker._sales_gate, worker._sales_gate:
        history = await worker._history_by_app(apps, end, deadline=deadline)
    assert history["123"].paid == AppleSalesTotals() and client.collect_sales_totals.await_count == 1

    started = asyncio.Event()

    async def wait_for_cancellation(app_id, end, *, deadline):
        started.set()
        await asyncio.Event().wait()

    client.collect_sales_totals = wait_for_cancellation
    cache = {}
    task = asyncio.create_task(worker._history_by_app(apps, end, cache))
    await started.wait()
    task.cancel()
    with pytest.raises(asyncio.CancelledError):
        await task
    assert cache == {}


async def test_single_scheduled_daily_matches_preview_one_line_per_value():
    worker, store, client = monitor("2026-10-27T08:30:00")
    target = date(2026, 10, 25)
    app = AnalyticsApp(name="ADBox", sales_history=SalesHistoryConfig(
        start_date=target, buyout_product_ids=("lifetime",), subscription_start_date=target,
    ))
    worker.config.apps = {"123": app}
    client.collect_sales_totals = AsyncMock(
        return_value=AppleSalesTotals(buyout_units=171, paid_subscribers=89),
    )
    assert await worker.run_once() == 1
    parts = store.complete.call_args.kwargs["messages"][0].parts
    assert parts[0].splitlines() == [
        "**【Apple 经营日报】**", "统计日：2026-10-25（经营 UTC，销售累计 PT）", "ADBox",
        "累计买断：171 笔", "累计付费订阅：89 人",
        "下载至付费转化率：[查看 Apple 后台](<https://appstoreconnect.apple.com/apps/123/appstore>)",
    ]
    store.load.return_value = [AppleBusinessSnapshot(app_id="123", report_date=target, metrics={})]
    worker.ratings = AsyncMock(return_value="")
    now = datetime.fromtimestamp(store.clock(), ZoneInfo("Asia/Shanghai"))
    assert await worker.business_report_parts(now, now, target, "daily", worker.config.apps) == parts


async def test_legacy_acquisition_requests_only_first_downloads_and_skips_unconfigured_apps():
    worker, store, client = monitor("2026-10-27T08:30:00")
    target = date(2026, 10, 25)
    apps = {"123": AnalyticsApp(name="已配置", sales_history=SalesHistoryConfig(
        start_date=target, buyout_product_ids=(),
    )), "456": AnalyticsApp(name="未配置")}
    client.collect_first_downloads_total = AsyncMock(side_effect=[None, 0])
    worker.ratings = AsyncMock(return_value="")
    now = datetime.fromtimestamp(store.clock(), ZoneInfo("Asia/Shanghai"))
    part, = await worker.business_report_parts(now + timedelta(minutes=16), now, target, "daily", apps)
    assert "已配置\n本期暂无可展示的数据。" in part
    assert "累计数据：" not in part
    assert "未配置\n本期暂无可展示的数据。" in part
    assert "查看 Apple 后台" not in part
    part, = await worker.business_report_parts(now + timedelta(minutes=16), now, target, "daily", apps)
    assert "首次下载：累计 0 次" in part and "待 Apple" not in part
    assert "/apps/123/appstore" in part and "/apps/456/appstore" not in part
    calls = client.collect_first_downloads_total.await_args_list
    assert all(args.args[:2] == ("123", target) for args in calls)


async def test_daily_pages_keep_identically_named_apps_scores_and_later_apps():
    worker, store, client = monitor()
    target = date(2026, 10, 24)
    app = AnalyticsApp(name="同名", sales_history=SalesHistoryConfig(
        start_date=target, buyout_product_ids=("lifetime",),
    ))
    apps = {"123": app, "456": app, "789": app.model_copy(update={"name": "第三款"})}
    async def collect(app_id, end, *, deadline):
        return AppleSalesTotals(buyout_units=int(app_id))

    client.collect_sales_totals = collect
    extra = "😀" * 2200
    worker.ratings = AsyncMock(side_effect=[f"评分（采集 2026-10-26）\nCN：{extra}\nUS：5 分", "", ""])
    now = datetime.fromtimestamp(store.clock(), ZoneInfo("Asia/Shanghai"))
    parts = await worker.business_report_parts(now + timedelta(minutes=20), now, target, "daily", apps)
    header = ["**【Apple 经营日报】**", "统计日：2026-10-24（经营 UTC，销售累计 PT）"]
    for part in parts:
        assert len(part.encode("utf-16-le")) <= 4000 and len(part.splitlines()) > 2
        assert part.splitlines()[:2] == header
    lines = [line for part in parts for line in part.splitlines()[2:] if line]
    links = [line for line in lines if line.startswith("下载至付费转化率：")]
    assert links == [f"下载至付费转化率：[查看 Apple 后台](<https://appstoreconnect.apple.com/apps/{k}/appstore>)"
                     for k in apps]
    assert "".join(line for line in lines if line not in links) == (
        "同名（123）累计买断：123 笔评分（采集 2026-10-26）CN：" + extra + "US：5 分"
        "同名（456）累计买断：456 笔第三款累计买断：789 笔"
    )


async def test_boundary_two_days_ago_seven_day_refresh_and_monday_weekly_without_history_flood():
    worker, store, client = monitor("2026-10-26T08:29:59")
    assert await worker.run_once() == 0
    client.collect.assert_not_awaited()
    worker, store, client = monitor()
    assert await worker.run_once() == 1
    assert [call.args[1] for call in client.collect.await_args_list] == [
        date(2026, 10, 18) + timedelta(days=i) for i in range(7)
    ]
    messages = store.complete.call_args.kwargs["messages"]
    assert [message.period for message in messages] == ["daily", "weekly"]
    assert (messages[0].start, messages[0].end) == (date(2026, 10, 24), date(2026, 10, 24))
    assert (messages[1].start, messages[1].end) == (date(2026, 10, 18), date(2026, 10, 24))
    assert store.complete.call_args.kwargs["next_poll_at"] == int(
        datetime(2026, 10, 27, 8, 30, tzinfo=ZoneInfo("Asia/Shanghai")).timestamp()
    )


@pytest.mark.parametrize(
    ("send_day", "report_day"),
    [
        ("2026-10-30T08:30:00", date(2026, 10, 28)),
        ("2026-10-31T08:30:00", date(2026, 10, 29)),
        ("2026-11-01T08:30:00", date(2026, 10, 30)),
        ("2027-01-01T08:30:00", date(2026, 12, 30)),
    ],
)
async def test_daily_report_uses_two_days_before_local_send_date(send_day, report_day):
    worker, store, client = monitor(send_day)
    assert await worker.run_once() == 1
    assert client.collect.await_args_list[-1].args[1] == report_day
    assert store.complete.call_args.kwargs["report_date"] == report_day
    daily = store.complete.call_args.kwargs["messages"][0]
    assert daily.start == daily.end == report_day
    assert f"统计日：{report_day.isoformat()}" in "\n".join(daily.parts)


async def test_historical_comparison_feedback_and_non_monday_daily_only():
    worker, store, client = monitor("2026-10-27T08:30:00")
    feedback = AsyncMock(return_value={"review_count": 2, "low_star_reviews": 1})
    worker.feedback = feedback
    assert await worker.run_once() == 1
    messages = store.complete.call_args.kwargs["messages"]
    assert len(messages) == 1 and messages[0].period == "daily"
    assert "UTC" in "\n".join(messages[0].parts)
    assert len(feedback.await_args_list) == 7
    store.load.assert_awaited_once_with("issuer", "123", date(2026, 10, 18), date(2026, 10, 18))


@pytest.mark.parametrize("failure", [RuntimeError("secret"), asyncio.CancelledError()])
async def test_failed_or_cancelled_collection_releases_without_partial_writes(failure):
    worker, store, client = monitor()
    client.collect.side_effect = failure
    if isinstance(failure, asyncio.CancelledError):
        with pytest.raises(asyncio.CancelledError):
            await worker.run_once()
    else:
        assert await worker.run_once() == 0
    if isinstance(failure, asyncio.CancelledError):
        store.release.assert_awaited_once_with("issuer", "123", "lease")
        store.fail.assert_not_awaited()
    else:
        store.fail.assert_awaited_once_with(
            "issuer", "123", "lease", date(2026, 10, 24), app_name="工具", notification_name=None,
        )
    store.complete.assert_not_awaited()


@pytest.mark.parametrize(
    "failure,reason",
    [(AnalyticsCollectionError("analytics_invalid_report"), "analytics_invalid_report"),
     (TimeoutError("private-download-url"), "analytics_collection_timeout"),
     (RuntimeError("private-download-url"), "analytics_unexpected_error")],
)
async def test_collection_failure_logs_safe_reason_without_exception_details(monkeypatch, failure, reason):
    messages = []
    monkeypatch.setattr("dwyeapi.notify.apple.analytics.service.get_logger",
                        lambda name: SimpleNamespace(error=messages.append, info=lambda *args: None))
    worker, store, client = monitor()
    client.collect.side_effect = failure
    assert await worker.run_once() == 0
    assert len(messages) == 1 and f"reason={reason}" in messages[0]
    assert "private-download-url" not in messages[0]
    store.complete.assert_not_awaited()
    store.fail.assert_awaited_once()


async def test_collection_diagnostics_identify_failed_day_and_elapsed_time(monkeypatch):
    """七日采集中途失败要留下具体统计日，不只记录最终目标日期。"""
    import dwyeapi.notify.apple.analytics.service as module

    messages = []
    logger = SimpleNamespace(
        info=lambda message, *args: messages.append(message % args), error=messages.append,
    )
    monkeypatch.setattr(module, "get_logger", lambda name: logger)
    ticks = iter([10.0, 12.5])
    monkeypatch.setattr(module, "time", SimpleNamespace(monotonic=lambda: next(ticks)), raising=False)
    worker, store, client = monitor()
    client.collect.side_effect = [
        AppleBusinessSnapshot(app_id="123", report_date=date(2026, 10, 18), metrics={}),
        AnalyticsCollectionError("analytics_request_error"),
    ]
    assert await worker.run_once() == 0
    failure = messages[-1]
    assert "reason=analytics_request_error" in failure
    assert "failed_day=2026-10-19" in failure and "report_date=2026-10-24" in failure
    assert "elapsed_ms=2500" in failure
    assert any("collection started" in message for message in messages)
    assert len({message.split("run_id=")[1].split()[0] for message in messages}) == 1
    store.complete.assert_not_awaited()


async def test_busy_or_completed_database_schedule_skips_collection():
    worker, store, client = monitor()
    store.claim.return_value = None
    assert await worker.run_once() == 0
    client.collect.assert_not_awaited()


async def test_optional_feedback_failure_does_not_block_core_analytics():
    worker, store, client = monitor()
    worker.feedback = AsyncMock(side_effect=RuntimeError("secret"))
    assert await worker.run_once() == 1
    snapshots = store.complete.call_args.args[3]
    assert all(s.metrics["review_count"].status == "unavailable" for s in snapshots)


async def test_daily_uses_previous_week_same_date_from_store():
    from dwyeapi.notify.apple.analytics.models import AnalyticsValue

    worker, store, client = monitor("2026-10-27T08:30:00")
    store.load.return_value = [
        AppleBusinessSnapshot(
            app_id="123",
            report_date=date(2026, 10, 18),
            metrics={
                "first_downloads": AnalyticsValue(value=2, status="available", source="Apple"),
            },
        )
    ]
    client.collect.side_effect = lambda app, day: AppleBusinessSnapshot(
        app_id=app,
        report_date=day,
        metrics={
            "first_downloads": AnalyticsValue(value=3, status="available", source="Apple"),
        },
    )
    assert await worker.run_once() == 1
    assert client.collect.await_count == 7
    rendered = "\n".join(store.complete.call_args.kwargs["messages"][0].parts)
    assert "首次下载：3（较上周同日 +50.0%）" in rendered
    store.load.assert_awaited_once_with("issuer", "123", date(2026, 10, 18), date(2026, 10, 18))


@pytest.mark.parametrize("daily_report_enabled", [True, False])
async def test_real_store_restart_refreshes_corrections_without_historical_send_flood(
    tmp_path, daily_report_enabled,
):
    from dwyeapi.database import create_async_engine_factory, create_session_factory
    from sqlalchemy import MetaData, select

    from dwyeapi.notify.apple.analytics.storage import EAnalyticsStore, build_analytics_tables

    engine = create_async_engine_factory(f"sqlite+aiosqlite:///{tmp_path / 'real.db'}")
    metadata, clock = (
        MetaData(),
        [datetime(2026, 10, 26, 8, 30, tzinfo=ZoneInfo("Asia/Shanghai")).timestamp()],
    )
    tables = build_analytics_tables(metadata)
    async with engine.begin() as connection:
        await connection.run_sync(metadata.create_all)
    sessions = create_session_factory(engine)
    worker, fake_store, client = monitor()
    worker.config.apps["123"] = AnalyticsApp(name="工具", daily_report_enabled=daily_report_enabled)
    worker.store = EAnalyticsStore(sessions, tables, clock=lambda: clock[0])
    try:
        assert await worker.run_once() == 1
        count = client.collect.await_count
        worker.store = EAnalyticsStore(sessions, tables, clock=lambda: clock[0])
        assert await worker.run_once() == 0
        assert client.collect.await_count == count
        clock[0] += 86400
        assert await worker.run_once() == 1
        async with sessions() as db:
            stored = (await db.execute(select(tables.snapshots))).all()
            queued = (await db.execute(select(tables.deliveries))).mappings().all()
        assert len(stored) == 8  # Seven-day replacement window, one new day.
        expected = [
            "analytics.daily",
            "analytics.daily",
            "analytics.weekly",
        ]
        assert sorted(row["event_type"] for row in queued) == (
            expected if daily_report_enabled else ["analytics.weekly"]
        )
    finally:
        await engine.dispose()


async def test_focused_daily_uses_one_sales_day_and_weekly_includes_business_data():
    worker, store, client = monitor()
    worker.config.focused_reports = True
    worker.config.apps["123"] = AnalyticsApp(name="工具", sales_history=SalesHistoryConfig(
        start_date=date(2026, 1, 1), buyout_product_ids=("lifetime",),
    ))
    client.collect_buyouts = AsyncMock(return_value=3)
    worker.ratings = AsyncMock(return_value="CN：评分数 +0")
    now = datetime.fromtimestamp(store.clock(), ZoneInfo("Asia/Shanghai"))
    day = date(2026, 10, 24)
    parts = await worker.business_report_parts(now, now - timedelta(hours=1), day, "daily", worker.config.apps)
    assert "买断：3 笔" in parts[0] and "累计" not in parts[0] and "评分数 +0" in parts[0]
    assert client.collect_buyouts.call_args.args == ("123", day, day)
    parts = await worker.business_report_parts(now + timedelta(minutes=16), now, day, "weekly", worker.config.apps)
    assert "经营周报" in parts[0] and "经营数据暂不可用" in parts[0] and "评分数 +0" in parts[0]
    assert client.collect_buyouts.await_count == 1


async def test_focused_daily_compares_consecutive_utc_days_and_preserves_missing_proceeds():
    worker, store, _ = monitor()
    worker.config.focused_reports = True
    worker.ratings = AsyncMock(return_value="评分")
    now = datetime.fromisoformat("2026-12-18T09:00:00+08:00")
    day = date(2026, 12, 16)

    def snapshot(offset, impressions, views, first, again):
        metrics = {
            key: {"value": count, "status": "available", "source": source}
            for key, count, source in (
                ("impressions", impressions, "App Store Discovery and Engagement Standard"),
                ("page_views", views, "App Store Discovery and Engagement Standard"),
                ("first_downloads", first, "App Downloads Standard"),
                ("redownloads", again, "App Downloads Standard"),
            )
        }
        metrics["proceeds_usd"] = {"status": "unavailable"}
        return AppleBusinessSnapshot(app_id="123", report_date=day - timedelta(days=offset), metrics=metrics)

    async def report():
        parts = await worker.business_report_parts(now, now, day, "daily", worker.config.apps)
        return parts[0]

    today = snapshot(0, 1843, 103, 39, 5)
    store.load.return_value = [snapshot(7, 1, 1, 1, 1), snapshot(1, 1805, 80, 35, 2), today]
    body = await report()
    assert "预计收益：Apple 未提供当日金额" in body
    assert "曝光次数：1843（较前日 +38）" in body
    assert "产品页浏览量：103（较前日 +23）" in body
    assert "总下载：44（较前日 +7）" in body
    assert "首次下载：39（较前日 +4）" in body
    assert "重新下载：5（较前日 +3）" in body

    store.load.return_value = [snapshot(7, 1, 1, 1, 1), today]
    today.metrics.pop("redownloads")
    today.metrics["proceeds_usd"] = AnalyticsValue(status="available", currency="USD", value=0)
    body = await report()
    assert "预计收益：USD 0.00" in body and "较前日" not in body
    assert "总下载：暂无数据" in body
    today.metrics["proceeds_usd"] = AnalyticsValue(status="pending")
    assert "预计收益：待更新" in await report()
