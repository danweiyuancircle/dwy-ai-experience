"""仓库外运行的实际 analytics wheel 验收；网络仅使用离线 Discord transport。"""

import asyncio
import importlib.metadata
import importlib.util
import json
import sys
from datetime import date
from decimal import Decimal
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

import requests
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import ec
from dwy_notify import ENotifier, NotificationConfig
from dwy_notify.sqlalchemy import ESQLAlchemyDeliveryQueue
from dwyeapi.database import create_async_engine_factory, create_session_factory
from sqlalchemy import MetaData, select

import dwy_apple_notify.analytics as analytics
from dwy_apple_notify.analytics import (
    AnalyticsValue,
    AppleAnalyticsConfig,
    AppleBusinessSnapshot,
    EAnalyticsStore,
    EAppleAnalyticsClient,
    apple_business_digest_content,
    build_analytics_tables,
)
from dwy_apple_notify.analytics.appearance import DEFAULT_APPEARANCE
from dwy_apple_notify.analytics.metrics import aggregate_reports


async def main(expected_version: str) -> None:
    """检查实际导入来源、默认时间、独立存储和真实发送器的离线链路。"""
    assert importlib.metadata.version("dwy-apple-notify") == expected_version
    assert Path(analytics.__file__).resolve().is_relative_to(Path(sys.prefix).resolve())
    for name in (
        "app_cloud", "apple_iap", "cloud_kernel", "adbox_server", "resend", "appstoreserverlibrary",
        "discord_webhook",
    ):
        assert importlib.util.find_spec(name) is None, name
    key = ec.generate_private_key(ec.SECP256R1())
    config = AppleAnalyticsConfig(
        apps={"1234567890": {"name": "Wheel Test", "daily_report_enabled": False}},
        issuer_id="12345678-1234-1234-1234-123456789012", key_id="ABCDEFGHIJ",
        private_key=key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
                                      serialization.NoEncryption()).decode(),
    )
    assert (config.timezone, config.send_hour, config.send_minute) == ("Asia/Shanghai", 8, 30)
    assert config.apps["1234567890"].daily_report_enabled is False
    client = EAppleAnalyticsClient(config)
    await client.aclose()
    rows = {
        "App Store Subscription State Report Standard": (
            "Date\tApp Apple Identifier\tState Metric\tCounts\n2026-10-30\t1234567890\tFull price\t4\n"
        ),
        "App Store Subscription Event Report Standard": (
            "Event Date\tApp Apple Identifier\tEvent Group\tEvent Name\tCounts\n"
            "2026-10-30\t1234567890\tPaid subscription start\tFull price subscription start activation\t2\n"
        ),
    }
    subscriptions = aggregate_reports("1234567890", date(2026, 10, 30), {
        source: EAppleAnalyticsClient._rows(raw.encode(), source) for source, raw in rows.items()
    })
    assert subscriptions.metrics["paid_subscriptions"].value == 4
    assert subscriptions.metrics["paid_starts"].value == 2
    snapshot = AppleBusinessSnapshot(app_id="1234567890", report_date=date(2026, 10, 25), metrics={
        "first_downloads": AnalyticsValue(value=Decimal(9), status="available", source="Downloads Standard"),
        "sales_usd": AnalyticsValue(value=Decimal("1.25"), status="available", currency="USD",
                                    source="App Store Purchases Standard"),
    })
    parts = apple_business_digest_content("Wheel Test", [snapshot])
    assert "首次下载：9" in "\n".join(parts) and "USD 1.25" in "\n".join(parts)
    assert all(len(part.encode("utf-16-le")) <= 4000 for part in parts)
    calls = []

    def receive(url, **kwargs):
        assert url.startswith("https://discord.com/api/webhooks/123456789/")
        assert kwargs["verify"] is True and kwargs["allow_redirects"] is False
        payload = kwargs["json"]
        assert payload["allowed_mentions"] == {"parse": []}
        assert payload["username"] == "经营日报报表"
        assert payload["avatar_url"].endswith("/report-daily.png")
        calls.append(payload["content"])
        response = requests.Response()
        response.status_code = 200
        response._content = json.dumps({"id": str(123456789 + len(calls))}).encode()
        return response

    with TemporaryDirectory(prefix="analytics-wheel-") as temporary:
        engine = create_async_engine_factory(f"sqlite+aiosqlite:///{Path(temporary) / 'analytics.db'}")
        metadata = MetaData()
        tables = build_analytics_tables(metadata)
        assert set(metadata.tables) == {
            "app_store_analytics_state", "app_store_analytics_snapshots", "app_store_analytics_deliveries",
            "app_store_analytics_download_history",
        }
        try:
            async with engine.begin() as connection:
                await connection.run_sync(metadata.create_all)
            sessions = create_session_factory(engine)
            store = EAnalyticsStore(sessions, tables, clock=lambda: 1800000000)
            token = await store.claim(config.issuer_id, snapshot.app_id, snapshot.report_date)
            assert token is not None
            assert await store.complete(config.issuer_id, snapshot.app_id, token, [snapshot],
                report_date=snapshot.report_date, messages=[("daily", snapshot.report_date,
                    snapshot.report_date, parts)], next_poll_at=1800086400)
            assert await store.claim(config.issuer_id, snapshot.app_id, snapshot.report_date) is None
            queue = ESQLAlchemyDeliveryQueue(sessions, tables.deliveries,
                notifier=ENotifier(NotificationConfig(targets={"daily": "discord://123456789/wheel-test-token"})),
                source="app_store_analytics", appearance=DEFAULT_APPEARANCE, clock=lambda: 1800000000)
            with patch("dwy_notify._transport.post", receive):
                assert await queue.process_pending() == len(parts)
            async with sessions() as db:
                assert set((await db.execute(select(tables.deliveries.c.status))).scalars()) == {"sent"}
            assert calls == parts
        finally:
            await engine.dispose()
    print(f"analytics wheel {expected_version}: Beijing 08:30, "
          "isolated imports, persistent outbox and Discord passed")


if __name__ == "__main__":
    asyncio.run(main(sys.argv[1]))
