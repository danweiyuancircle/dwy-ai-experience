"""经营快照、租约与 outbox 必须由同一事务保护。"""

import asyncio
from datetime import UTC, date, datetime
from decimal import Decimal
from types import SimpleNamespace
from unittest.mock import ANY, AsyncMock, call

import pytest
from dwyeapi.database import create_async_engine_factory, create_session_factory
from sqlalchemy import MetaData, event, select

from dwy_apple_notify.analytics import AppleSalesTotals, PaidUserSummary, SalesHistoryConfig
from dwy_apple_notify.analytics.formatting import _app_report_parts
from dwy_apple_notify.analytics.models import AnalyticsApp, AnalyticsValue, AppleBusinessSnapshot
from dwy_apple_notify.analytics.runtime import _AnalyticsDeliveryQueue
from dwy_apple_notify.analytics.service import EAnalyticsMonitor
from dwy_apple_notify.analytics.storage import EAnalyticsStore, build_analytics_tables


@pytest.fixture
async def storage(tmp_path):
    engine = create_async_engine_factory(f"sqlite+aiosqlite:///{tmp_path / 'analytics.db'}")
    metadata = MetaData()
    tables = build_analytics_tables(metadata)
    async with engine.begin() as connection:
        await connection.run_sync(metadata.create_all)
    yield create_session_factory(engine), tables, engine
    await engine.dispose()


async def test_download_history_is_durable_idempotent_and_scoped(storage):
    sessions, tables, _ = storage
    store = EAnalyticsStore(sessions, tables)
    day = date(2026, 10, 25)
    await store.save_download_instance("issuer", "123", "snapshot:1", day, True, {day: 7})
    await store.save_download_instance("issuer", "123", "snapshot:1", day, True, {})
    await store.save_download_instance("issuer", "123", "instance2", day, False, {day: 0})
    await store.cleanup("issuer", 7)
    reloaded = EAnalyticsStore(sessions, tables)
    assert await reloaded.load_download_history("issuer", "123") == {
        "snapshot:1": (day, True, {day: 7}), "instance2": (day, False, {day: 0}),
    }
    assert await reloaded.load_download_history("other-issuer", "123") == {}
    assert await reloaded.load_download_history("issuer", "456") == {}


def snapshot(day=date(2026, 10, 25), value="3"):
    return AppleBusinessSnapshot(
        app_id="123",
        report_date=day,
        metrics={
            "sales_usd": AnalyticsValue(
                value=Decimal(value), status="available", currency="USD", source="Purchases"
            ),
        },
    )


async def rows(storage, name):
    async with storage[0]() as db:
        return (await db.execute(select(getattr(storage[1], name)))).mappings().all()


async def finish(store, token, *, issuer="issuer", day=date(2026, 10, 25), value="3"):
    return await store.complete(
        issuer,
        "123",
        token,
        [snapshot(day, value)],
        report_date=day,
        messages=[("daily", day, day, ["content"])],
        next_poll_at=2000,
    )


def test_table_definitions_are_injected_and_names_bounded():
    tables = build_analytics_tables(MetaData())
    assert tables.state.primary_key.columns.keys() == ["issuer_id", "app_id"]
    assert tables.snapshots.primary_key.columns.keys() == ["issuer_id", "app_id", "report_date"]
    assert tables.deliveries.c.app_id.type.length == 255
    with pytest.raises(ValueError):
        build_analytics_tables(MetaData(), "a" * 52)


async def test_snapshot_roundtrip_account_isolation_and_restart_dedup(storage):
    store = EAnalyticsStore(*storage[:2], clock=lambda: 1000)
    token = await store.claim("issuer", "123", date(2026, 10, 25))
    assert await finish(store, token)
    assert (
        await EAnalyticsStore(*storage[:2], clock=lambda: 1001).claim("issuer", "123", date(2026, 10, 25))
        is None
    )
    loaded = await store.load("issuer", "123", date(2026, 10, 25), date(2026, 10, 25))
    assert loaded == [snapshot()]
    assert await store.load("other", "123", date(2026, 10, 25), date(2026, 10, 25)) == []
    other = await store.claim("other", "123", date(2026, 10, 25))
    assert await finish(store, other, issuer="other")
    assert len(await rows(storage, "snapshots")) == 2
    assert len({r["app_id"] for r in await rows(storage, "deliveries")}) == 2


async def test_combined_reports_wait_and_send_one_row_per_period(storage):
    clock = [datetime(2026, 11, 9, 8, 30, tzinfo=UTC).timestamp()]
    store = EAnalyticsStore(*storage[:2], clock=lambda: clock[0])
    config = SimpleNamespace(
        issuer_id="issuer", timezone="UTC", send_hour=8, send_minute=30, retention_days=400,
        apps={"123": AnalyticsApp(name="工具"), "456": AnalyticsApp(name="阅读", daily_report_enabled=False)},
        revenue_reports_enabled=False,
    )
    active = {"123", "456"}
    ready = False

    async def selected():
        return active

    async def targets():
        return {"operations": "verified-fingerprint"}

    async def collect(app_id, day, period=None):
        data = snapshot(day).model_copy(update={"app_id": app_id})
        if period is None:
            return data
        return data.model_copy(update={"metrics": {
            key: AnalyticsValue(value=Decimal("5"), status="available", currency="USD")
            for key in ("sales_usd", "refunds_usd", "proceeds_usd")
        }})

    async def ratings(app_id, period, end, now):
        if period == "daily" and not ready:
            return None
        return f"评分 {app_id} {end}"

    async def paid_users(app_id, end):
        if app_id == "123":
            return PaidUserSummary(current=(end.day, 2), cumulative=(end.day + 5, 0))
        return (0, 0)

    worker = EAnalyticsMonitor(
        config, store, SimpleNamespace(collect=collect, collect_revenue=collect), paid_users=paid_users,
        ratings=ratings, selected_apps=selected, targets=targets,
    )
    assert await worker.run_once() == 2
    assert len(await rows(storage, "snapshots")) == 14
    first = {row["event_type"]: row for row in await rows(storage, "deliveries")}
    assert set(first) == {"analytics.weekly", "analytics.revenue_monthly"}
    now = datetime.fromtimestamp(clock[0], UTC)
    target = date(2026, 11, 7)
    daily_apps = {"123": config.apps["123"]}
    assert await worker.business_report_parts(now, now, target, "daily", daily_apps) is None
    weekly = await worker.business_report_parts(now, now, target, "weekly", config.apps)
    assert weekly == [first["analytics.weekly"]["payload"]["content"]]
    assert await worker.business_report_parts(now, now, target, "daily", {}) == []
    assert len(await rows(storage, "deliveries")) == 2
    monthly = first["analytics.revenue_monthly"]["payload"]["content"]
    assert "Apple 经营月报" in monthly and "评分 456 2026-10-31" in monthly and "退款额" in monthly
    ready = True
    clock[0] += 60
    await asyncio.gather(worker.run_once(), worker.run_once())
    deliveries = await rows(storage, "deliveries")
    assert len(deliveries) == 3
    assert all(
        row["payload"]["notifications"]["operations"]["fingerprint"] == "verified-fingerprint"
        for row in deliveries
    )
    by_event = {row["event_type"]: row["payload"]["content"] for row in deliveries}
    assert {
        row["event_type"]: (
            row["payload"]["appearance"]["username"],
            row["payload"]["appearance"]["avatar_url"].rsplit("/", 1)[-1],
        )
        for row in deliveries
    } == {
        "analytics.daily": ("经营日报报表", "report-daily.png"),
        "analytics.weekly": ("经营周报报表", "report-weekly.png"),
        "analytics.revenue_monthly": ("经营月报报表", "report-monthly.png"),
    }
    preview = await worker.business_report_parts(now, now, target, "daily", daily_apps)
    assert preview == [by_event["analytics.daily"]]
    assert len(await rows(storage, "deliveries")) == 3
    assert "工具" in by_event["analytics.daily"] and "阅读" not in by_event["analytics.daily"]
    assert "评分 123 2026-11-07" in by_event["analytics.weekly"]
    assert "评分 456 2026-11-07" in by_event["analytics.weekly"]
    for period, end_day in (("daily", 7), ("weekly", 7), ("revenue_monthly", 31)):
        body = by_event["analytics." + period]
        if period == "daily":
            app_lines = body.splitlines()[2:]
        else:
            report_lines = body.splitlines()
            first_app, second_app = report_lines.index("工具"), report_lines.index("阅读")
            assert report_lines[second_app - 1] == ""
            app_lines = report_lines[first_app:second_app - 1]
            other_lines = report_lines[second_app:]
            assert other_lines[:2] == ["阅读", "期末付费用户（已记录 Apple 账号）：0（买断 0，仅订阅 0）"]
            assert other_lines[-1] == f"评分 456 2026-{'11-07' if period == 'weekly' else '10-31'}"
            assert app_lines[-1] == other_lines[-1].replace("456", "123")
            metrics = app_lines[3:-1]
            if period == "weekly":
                assert metrics == ["销售额：USD 21.00"]
            else:
                assert metrics == [
                    "销售额（退款前）：USD 10.00（较上期 +0.00）",
                    "退款额：USD 5.00（较上期 +0.00）",
                    "开发者预估净收益：USD 5.00（较上期 +0.00）",
                ]
        assert app_lines[:3] == [
            "工具",
            f"期末付费用户（已记录 Apple 账号）：{end_day + 2}（买断 {end_day}，仅订阅 2）",
            f"累计付费用户（已记录 Apple 账号）：买断 {end_day + 5}，订阅 0",
        ]
    sent = []

    async def send(body):
        sent.append(body)
        return "message-id"

    queue = _AnalyticsDeliveryQueue(
        storage[0], storage[1].deliveries, send, source="app_store_analytics",
        selected_apps=selected, clock=lambda: clock[0],
    )
    active.remove("456")
    assert await queue.process_pending() == 1
    assert sent == [by_event["analytics.daily"]]


async def test_sales_history_shared_by_daily_weekly_monthly_and_refreshed_in_preview(storage):
    now = datetime(2026, 11, 9, 8, 30, tzinfo=UTC)
    store = EAnalyticsStore(*storage[:2], clock=now.timestamp)
    app = AnalyticsApp(name="工具", sales_history=SalesHistoryConfig(
        start_date=date(2026, 1, 1), buyout_product_ids=("lifetime",),
        subscription_start_date=date(2026, 1, 1),
    ))
    config = SimpleNamespace(
        issuer_id="issuer", timezone="UTC", send_hour=8, send_minute=30, retention_days=400,
        apps={"123": app}, revenue_reports_enabled=False,
    )

    async def collect(app_id, day, period=None):
        return snapshot(day).model_copy(update={"metrics": {
            key: AnalyticsValue(value=Decimal("5"), status="available", currency="USD")
            for key in ("sales_usd", "refunds_usd", "proceeds_usd")
        }})

    end, month_end = date(2026, 11, 7), date(2026, 10, 31)
    sales = AsyncMock(side_effect=[
        AppleSalesTotals(buyout_units=0, paid_subscribers=7,
                        paid_subscribers_by_duration={"month": 0, "year": 7, "other": 0}),
        AppleSalesTotals(buyout_units=9),
        RuntimeError("private"),
        AppleSalesTotals(buyout_units=1, paid_subscribers=8),
    ])
    downloads = AsyncMock(side_effect=[
        {"first_downloads": (end, 100), "redownloads": (end, 20),
         "impressions": (date(2026, 11, 6), 900), "page_views": (end, 56)},
        {"first_downloads": (month_end, 77), "redownloads": (date(2026, 10, 30), 19)},
        {"first_downloads": (end, 0)}, RuntimeError("private downloads"),
    ])
    legacy = AsyncMock()
    worker = EAnalyticsMonitor(
        config, store, SimpleNamespace(collect=collect, collect_revenue=collect, collect_sales_totals=sales,
                                       collect_acquisition_totals_as_of=downloads),
        ratings=AsyncMock(return_value="评分"), paid_users=legacy,
    )
    assert await worker.run_once() == 1
    messages = {row["event_type"]: row["payload"]["content"] for row in await rows(storage, "deliveries")}
    assert sales.await_args_list == [call("123", end, deadline=ANY), call("123", month_end, deadline=ANY)]
    daily = messages["analytics.daily"].splitlines()
    assert daily[:5] == ["**【Apple 经营日报】**", "统计日：2026-11-07（经营 UTC，销售累计 PT）", "工具",
                         "累计买断：0 笔", "累计付费订阅：7 人（月付 0，年付 7）"]
    assert daily.count("工具") == 1
    conversion = "下载至付费转化率：[查看 Apple 后台](<https://appstoreconnect.apple.com/apps/123/appstore>)"
    assert daily.index("退款金额：USD 5.00") < daily.index(conversion) < daily.index("首次下载：累计 100 次")
    assert "曝光次数：累计至 2026-11-06 900 次" in daily and "产品页访问次数：累计 56 次" in daily
    assert "重新下载：累计 20 次" in daily and all("待 Apple" not in line for line in daily)
    weekly = messages["analytics.weekly"].splitlines()
    assert "累计买断（截至 2026-11-07，PT）：0 笔" in weekly
    assert "累计付费订阅（截至 2026-11-07，PT）：7 人（月付 0，年付 7）" in weekly
    assert "累计首次下载（截至 2026-11-07，UTC）：100 次" in messages["analytics.weekly"]
    assert "累计曝光次数（截至 2026-11-06，UTC）：900 次" in messages["analytics.weekly"]
    monthly = messages["analytics.revenue_monthly"]
    assert "工具\n累计买断（截至 2026-10-31，PT）：9 笔" in monthly
    assert "付费订阅" not in monthly
    assert "累计首次下载（截至 2026-10-31，UTC）：77 次" in monthly
    assert "累计重新下载（截至 2026-10-30，UTC）：19 次" in monthly
    assert "累计曝光次数" not in monthly and "累计产品页访问次数" not in monthly
    assert "累计数据：" not in messages["analytics.weekly"]
    assert "累计数据：" not in monthly
    missing = await worker.business_report_parts(now, now, end, "daily", config.apps)
    assert "累计买断：" not in missing[0] and "累计付费订阅：" not in missing[0]
    assert "首次下载：累计 0 次" in missing[0]
    assert "累计数据：" not in missing[0]
    preview = await worker.business_report_parts(now, now, end, "daily", config.apps)
    assert "工具\n累计买断：1 笔\n累计付费订阅：8 人" in preview[0]
    assert "首次下载：累计" not in preview[0] and "累计数据：" not in preview[0]
    assert downloads.await_args_list == sales.await_args_list
    legacy.assert_not_awaited()
    assert sales.await_count == 4 and len(await rows(storage, "deliveries")) == 3


async def test_combined_monthly_waits_for_latest_closed_month_without_backfill(storage):
    clock = [datetime(2026, 12, 2, 8, 30, tzinfo=UTC).timestamp()]
    store = EAnalyticsStore(*storage[:2], clock=lambda: clock[0])
    config = SimpleNamespace(
        issuer_id="issuer", timezone="UTC", apps={"123": AnalyticsApp(name="工具")},
        revenue_reports_enabled=False,
    )

    async def collect(app_id, day, period):
        return snapshot(day).model_copy(update={"metrics": {
            key: AnalyticsValue(value=Decimal("5"), status="available", currency="USD")
            for key in ("sales_usd", "refunds_usd", "proceeds_usd")
        }})

    async def ratings(app_id, period, end, now):
        return f"评分 {end}"

    worker = EAnalyticsMonitor(config, store, SimpleNamespace(collect_revenue=collect), ratings=ratings)
    await worker._run_revenue(date(2026, 12, 2))
    assert await rows(storage, "deliveries") == []
    clock[0] += 3 * 86400
    await worker._run_revenue(date(2026, 12, 5))
    deliveries = await rows(storage, "deliveries")
    assert len(deliveries) == 1
    assert "评分 2026-11-30" in deliveries[0]["payload"]["content"]


def test_app_report_paginates_without_losing_metrics_or_app_names():
    header = "**【Apple 经营周报】**"
    long_rating = "𠀀" * 1050 + "@评分"
    report = _app_report_parts(header, [
        ("0", "工具", [long_rating]),
        *[(str(i), "工具", ["首次下载：42", "CN：4.80 分（12 条）"]) for i in range(1, 40)],
    ])
    assert all(page.startswith(header + "\n") and len(page.encode("utf-16-le")) <= 4000 for page in report)
    assert report[0].splitlines()[1] == report[1].splitlines()[1] == "工具（0）"
    assert "".join(line for page in report[:2] for line in page.splitlines() if "𠀀" in line) == (
        long_rating.replace("@", "＠")
    )
    lines = "\n".join(report).splitlines()
    for i in range(1, 40):
        index = lines.index(f"工具（{i}）")
        assert lines[index + 1:index + 3] == ["首次下载：42", "CN：4.80 分（12 条）"]


async def test_revenue_retries_missing_period_and_queues_complete_totals_once(storage):
    day = date(2026, 2, 6)
    clock = [datetime(2026, 2, 6, tzinfo=UTC).timestamp()]
    store = EAnalyticsStore(*storage[:2], clock=lambda: clock[0])
    config = SimpleNamespace(
        issuer_id="issuer", apps={"123": AnalyticsApp(name="工具"), "456": AnalyticsApp(name="阅读")},
    )
    ready = False

    async def collect(app_id, start, period):
        assert period in ("weekly", "monthly")
        values = (
            {"sales_usd": "90", "refunds_usd": "10", "proceeds_usd": "65"} if ready else {}
        )
        return AppleBusinessSnapshot(
            app_id=app_id, report_date=start, metrics={
                key: AnalyticsValue(value=Decimal(value), status="available", currency="USD")
                for key, value in values.items()
            },
        )

    async def paid_users(app_id, end):
        if app_id == "456":
            raise RuntimeError("private")
        return PaidUserSummary(current=(1, end.day), cumulative=(None, end.day))

    worker = EAnalyticsMonitor(config, store, SimpleNamespace(collect_revenue=collect), paid_users=paid_users)
    await worker._run_revenue(day)
    assert not await rows(storage, "deliveries")
    ready = True
    clock[0] += 86400
    await worker._run_revenue(date(2026, 2, 7))
    clock[0] += 86400
    await worker._run_revenue(date(2026, 2, 8))
    deliveries = await rows(storage, "deliveries")
    assert {row["event_type"] for row in deliveries} == {
        "analytics.revenue_weekly", "analytics.revenue_monthly",
    }
    assert len(deliveries) == 2
    content = "\n".join(row["payload"]["content"] for row in deliveries)
    assert "2026-01-26 至 2026-02-01" in content
    assert "2026-01-01 至 2026-01-31" in content
    assert "工具\n期末付费用户（已记录 Apple 账号）：2（买断 1，仅订阅 1）" in content
    assert "工具\n期末付费用户（已记录 Apple 账号）：32（买断 1，仅订阅 31）" in content
    for row in deliveries:
        end_day = 1 if row["event_type"] == "analytics.revenue_weekly" else 31
        assert f"累计付费用户（已记录 Apple 账号）：订阅 {end_day}" in row["payload"]["content"]
    assert "阅读\n销售额（退款前）：USD 100.00" in content
    assert "退款额：USD 10.00" in content
    assert "开发者预估净收益：USD 65.00" in content
    assert "**合计**\n销售额（退款前）：USD 200.00" in content


async def test_takeover_fences_complete_release_and_corrected_versions_replace(storage):
    clock = [1000]
    store = EAnalyticsStore(*storage[:2], clock=lambda: clock[0])
    old = await store.claim("issuer", "123", date(2026, 10, 25), lease_seconds=10)
    assert await store.claim("issuer", "123", date(2026, 10, 25)) is None
    clock[0] += 10
    assert not await finish(store, old)
    new = await store.claim("issuer", "123", date(2026, 10, 25))
    await store.release("issuer", "123", old)
    assert (await rows(storage, "state"))[0]["lease_token"] == new
    assert await finish(store, new)
    clock[0] = 2000
    token = await store.claim("issuer", "123", date(2026, 10, 26))
    assert await finish(store, token, day=date(2026, 10, 26))
    assert len(await rows(storage, "deliveries")) == 2
    # 同一期间的重查可以修正快照，但不能重复入队。
    clock[0] = 3000
    token = await store.claim("issuer", "123", date(2026, 10, 27))
    assert await store.complete(
        "issuer",
        "123",
        token,
        [snapshot(value="4")],
        report_date=date(2026, 10, 27),
        messages=[("daily", date(2026, 10, 25), date(2026, 10, 25), ["changed"])],
        next_poll_at=4000,
    )
    assert len(await rows(storage, "deliveries")) == 2
    assert (await store.load("issuer", "123", date(2026, 10, 25), date(2026, 10, 25)))[0].metrics[
        "sales_usd"
    ].value == 4


async def test_outbox_failure_rolls_back_snapshot_and_schedule(storage):
    store = EAnalyticsStore(*storage[:2], clock=lambda: 1000)
    token = await store.claim("issuer", "123", date(2026, 10, 25))

    def reject(connection, cursor, statement, parameters, context, executemany):
        if statement.startswith("INSERT INTO app_store_analytics_deliveries"):
            raise RuntimeError("injected failure")

    event.listen(storage[2].sync_engine, "before_cursor_execute", reject)
    try:
        with pytest.raises(RuntimeError, match="injected failure"):
            await finish(store, token)
    finally:
        event.remove(storage[2].sync_engine, "before_cursor_execute", reject)
    assert await rows(storage, "snapshots") == []
    assert (await rows(storage, "state"))[0]["last_report_date"] is None


async def test_concurrent_workers_claim_once_and_cleanup_is_account_scoped(storage):
    store = EAnalyticsStore(*storage[:2], clock=lambda: 1000)
    claims = await asyncio.gather(*(store.claim("issuer", "123", date(2026, 10, 25)) for _ in range(5)))
    assert sum(token is not None for token in claims) == 1
    assert await finish(store, next(token for token in claims if token))
    token = await store.claim("other", "123", date(2026, 10, 25))
    assert await finish(store, token, issuer="other")
    store.clock = lambda: 1000 + 401 * 86400
    assert await store.cleanup("issuer", 400) == 2
    assert len(await rows(storage, "snapshots")) == 1
    assert len(await rows(storage, "deliveries")) == 1


async def test_queue_orders_deterministic_message_parts(storage):
    from dwy_notify.sqlalchemy import ESQLAlchemyDeliveryQueue

    store = EAnalyticsStore(*storage[:2], clock=lambda: 1000)
    token = await store.claim("issuer", "123", date(2026, 10, 25))
    assert await store.complete(
        "issuer",
        "123",
        token,
        [snapshot()],
        report_date=date(2026, 10, 25),
        messages=[("daily", date(2026, 10, 25), date(2026, 10, 25), ["first", "second", "third"])],
        next_poll_at=2000,
    )
    received = []

    async def sender(content):
        received.append(content)
        return "message-1"

    queue = ESQLAlchemyDeliveryQueue(
        storage[0], storage[1].deliveries, sender, source="app_store_analytics", clock=lambda: 1000
    )
    assert await queue.process_pending() == 3
    assert received == ["first", "second", "third"]


async def test_failure_alert_is_fenced_deduplicated_and_does_not_block_success(storage):
    clock = [1000]
    store = EAnalyticsStore(*storage[:2], clock=lambda: clock[0])
    day = date(2026, 10, 25)
    token = await store.claim("issuer", "123", day)
    assert await store.fail("issuer", "123", token, day, app_name="工具")
    assert await store.claim("issuer", "123", day) is None
    clock[0] += 60
    token = await store.claim("issuer", "123", day)
    assert await store.fail("issuer", "123", token, day, app_name="工具")
    alerts = await rows(storage, "deliveries")
    assert len(alerts) == 1 and alerts[0]["event_type"] == "analytics.collection_failed"
    assert (
        "ANALYTICS_COLLECTION_FAILED" in alerts[0]["payload"]["content"]
        and "2026-10-25" in alerts[0]["payload"]["content"]
    )
    clock[0] += 60
    old = await store.claim("issuer", "123", day, lease_seconds=1)
    clock[0] += 1
    token = await store.claim("issuer", "123", day)
    assert not await store.fail("issuer", "123", old, day, app_name="工具")
    assert await finish(store, token)
    assert sorted(r["event_type"] for r in await rows(storage, "deliveries")) == [
        "analytics.collection_failed",
        "analytics.daily",
    ]


async def test_failure_outbox_error_keeps_owned_lease_and_does_not_advance_schedule(storage):
    store = EAnalyticsStore(*storage[:2], clock=lambda: 1000)
    day = date(2026, 10, 25)
    token = await store.claim("issuer", "123", day)

    def reject(connection, cursor, statement, parameters, context, executemany):
        if statement.startswith("INSERT INTO app_store_analytics_deliveries"):
            raise RuntimeError("injected failure")

    event.listen(storage[2].sync_engine, "before_cursor_execute", reject)
    try:
        with pytest.raises(RuntimeError):
            await store.fail("issuer", "123", token, day, app_name="工具")
    finally:
        event.remove(storage[2].sync_engine, "before_cursor_execute", reject)
    row = (await rows(storage, "state"))[0]
    assert row["lease_token"] == token and row["next_poll_at"] == 0 and row["last_report_date"] is None
