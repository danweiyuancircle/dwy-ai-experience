"""Sales and Trends 的账号级文件按应用过滤，历史完整时才形成累计值。"""

import asyncio
import gzip
from datetime import date

import httpx
import pytest
from pydantic import ValidationError

from dwyeapi.notify.apple.analytics import sales
from dwyeapi.notify.apple.analytics.models import AppleSalesTotals, SalesHistoryConfig

_BUY = "Parent Identifier\tSKU\tProduct Type Identifier\tUnits\tCustomer Price\tCustomer Currency"
_SUB = "App Apple ID\tSubscriber ID\tUnits\tCustomer Price\tCustomer Currency\tRefund"
_NO_SUBSCRIBERS = AppleSalesTotals(
    paid_subscribers=0, paid_subscribers_by_duration={"month": 0, "year": 0, "other": 0},
)


def report(header, *rows):
    data = gzip.compress(("\n".join((header, *rows)) + "\n").encode())
    return httpx.Response(200, stream=httpx.ByteStream(data))


def missing(detail="There were no sales for the date specified.", status=404):
    return httpx.Response(status, json={"errors": [{"code": "NOT_FOUND", "detail": detail}]})


def history(start, subs=None, products=("lifetime",)):
    return SalesHistoryConfig(start_date=start, buyout_product_ids=products, subscription_start_date=subs)


async def collect(monkeypatch, available, config, end, reply):
    monkeypatch.setattr(sales, "_publication_day", lambda: available)
    requests = []
    active = peak = 0

    async def transport(request):
        nonlocal active, peak
        assert request.url.host == "api.appstoreconnect.apple.com"
        assert request.method == "GET" and request.headers["Authorization"] == "Bearer test"
        if request.url.path == "/v1/apps/123":
            assert request.url.params["fields[apps]"] == "sku"
            return httpx.Response(
                200, json={"data": {"id": "123", "type": "apps", "attributes": {"sku": "app"}}}
            )
        assert request.url.path == "/v1/salesReports"
        params = request.url.params
        assert params["filter[vendorNumber]"] == "456"
        kind, freq, day = (params[f"filter[{key}]"] for key in ("reportType", "frequency", "reportDate"))
        assert params["filter[version]"] == ("1_3" if kind == "SUBSCRIBER" else "1_0")
        assert params["filter[reportSubType]"] == ("DETAILED" if kind == "SUBSCRIBER" else "SUMMARY")
        active += 1
        peak = max(active, peak)
        await asyncio.sleep(0)
        active -= 1
        requests.append((kind, freq, day))
        return reply(kind, freq, day)

    async with httpx.AsyncClient(transport=httpx.MockTransport(transport)) as client:
        result = await sales.collect_sales_totals(client, lambda: "test", "456", "123", config, end)
    assert peak <= 4
    return result, requests


async def test_paid_rows_only_and_distinct_per_app_across_days(monkeypatch):
    first = date(2026, 11, 28)

    def reply(kind, freq, day):
        if kind == "SALES":
            return report(
                _BUY,
                "app\tlifetime\tIA1\t2.0\t9.99\tUSD",
                "app\tlifetime\tIA1-M\t1\t9.99\tUSD",
                "app\tlifetime\tFI1\t3\t9.99\tUSD",
                "app\tlifetime\tIA3\t12\t9.99\tUSD",
                "else\tlifetime\tIA1\t20\t9.99\tUSD",
                "app\tother\tIA1\t1\t9.99\tUSD",
                "app\tlifetime\tIA1\t-1\t-9.99\tUSD",
                "app\tlifetime\tIA1\t1\t0\tUSD",
            )
        return report(
            _SUB,
            "123\t111\t1\t1.99\tEUR\t",
            "123\t222\t1\t0\tUSD\t",
            "123\t\t1\t-9.99\tUSD\tYes",
            "123\t333\t1\t9.99\tUSD\tYes",
            "456\t444\t1\t9.99\tUSD\t",
            f"123\t{day[-2:]}\t1\t4\tUSD\t",
        )

    totals, requests = await collect(
        monkeypatch, date(2026, 12, 2), history(first, first), date(2026, 11, 30), reply
    )
    assert totals == AppleSalesTotals(buyout_units=18, paid_subscribers=4)
    assert len(requests) == 6


@pytest.mark.parametrize("reverse", [False, True])
async def test_last_paid_event_determines_each_historical_subscriber_duration(monkeypatch, reverse):
    first, end = date(2026, 11, 24), date(2026, 11, 26)
    header = _SUB + "\tEvent Date\tStandard Subscription Duration\tSubscription Offer Duration"

    def reply(kind, freq, day):
        # The last file can carry older events. Neither row order nor the offer term defines the latest plan.
        if day == "2026-11-24":
            rows = ["123\t111\t1\t1\tUSD\t\t2026-11-24\t1 Month\t1 Year",
                    "123\t222\t1\t1\tUSD\t\t2026-11-24\t1 Month\t7 Days",
                    "123\t333\t1\t1\tUSD\t\t2026-11-24\t6 Months\t7 Days"]
        elif day == "2026-11-25":
            rows = ["123\t111\t1\t1\tUSD\t\t2026-11-25\t1 Year\t1 Month",
                    "123\t111\t1\t1\tUSD\t\t2026-11-25\t1 Year\t7 Days"]
        else:
            rows = ["123\t111\t1\t1\tUSD\t\t2026-11-24\t1 Month\t",
                    "123\t222\t1\t1\tUSD\tYes\t2026-11-26\t1 Year\t",
                    "123\t222\t1\t0\tUSD\t\t2026-11-26\t1 Year\t",
                    "456\t444\t1\t1\tUSD\t\t2026-11-26\t1 Year\t",
                    "123\t555\t1\t1\tUSD\t\t2026-11-27\t1 Year\t"]
        return report(header, *(reversed(rows) if reverse else rows))

    totals, _ = await collect(monkeypatch, date(2026, 12, 2), history(first, first, ()), end, reply)
    assert totals == AppleSalesTotals(
        paid_subscribers=3, paid_subscribers_by_duration={"month": 1, "year": 1, "other": 1},
    )


@pytest.mark.parametrize(("latest", "previous", "breakdown"), [
    ("1 Year", "1 Month", None),
    ("1 Month", "1 Year", None),
    ("", "1 Month", None),
    ("not a known term", "1 Month", None),
    ("1 Month", "1 Month", {"month": 1, "year": 0, "other": 0}),
])
async def test_same_day_duration_conflict_preserves_subscriber_total(
    monkeypatch, latest, previous, breakdown,
):
    day = date(2026, 11, 29)
    prefix = "123\t111\t1\t1\tUSD\t\t2026-11-29\t"
    totals, _ = await collect(
        monkeypatch, date(2026, 12, 2), history(day, day, ()), day,
        lambda *_: report(
            _SUB + "\tEvent Date\tStandard Subscription Duration", prefix + previous, prefix + latest,
        ),
    )
    assert totals == AppleSalesTotals(paid_subscribers=1, paid_subscribers_by_duration=breakdown)


@pytest.mark.parametrize(("columns", "values"), [
    ("Event Date", "2026-11-29"),
    ("Standard Subscription Duration", "1 Year"),
    ("Event Date\tStandard Subscription Duration", "bad-date\t1 Year"),
    ("Event Date\tStandard Subscription Duration", "2026-11-29"),
])
async def test_missing_optional_fields_keep_paid_subscriber_count(monkeypatch, columns, values):
    day = date(2026, 11, 29)
    totals, _ = await collect(
        monkeypatch, date(2026, 12, 2), history(day, day, ()), day,
        lambda *_: report(_SUB + "\t" + columns, "123\t111\t1\t4\tUSD\t\t" + values),
    )
    assert totals == AppleSalesTotals(paid_subscribers=1)


@pytest.mark.parametrize("counts", [{"month": 2, "year": 0}, {"month": 2, "year": 1, "other": 0}])
def test_duration_counts_require_complete_reconciliation(counts):
    with pytest.raises(ValidationError, match="paid subscriber total"):
        AppleSalesTotals(paid_subscribers=2, paid_subscribers_by_duration=counts)


async def test_year_month_day_partition_with_publication_lags_and_no_double_count(monkeypatch):
    totals, requests = await collect(
        monkeypatch, date(2026, 12, 2), history(date(2025, 1, 1)), date(2026, 11, 30), lambda *_: missing()
    )
    assert totals == AppleSalesTotals(buyout_units=0)
    assert sorted(row[2] for row in requests if row[1] == "YEARLY") == ["2025"]
    assert sum(row[1] == "MONTHLY" for row in requests) == 10
    assert sum(row[1] == "DAILY" for row in requests) == 30


async def test_early_january_falls_back_to_available_months_and_december_days(monkeypatch):
    totals, requests = await collect(
        monkeypatch, date(2026, 1, 2), history(date(2025, 1, 1)), date(2025, 12, 31), lambda *_: missing()
    )
    assert totals.buyout_units == 0
    assert sum(row[1] == "MONTHLY" for row in requests) == 11
    assert sum(row[1] == "DAILY" for row in requests) == 31


@pytest.mark.parametrize(
    ("start", "end", "expected"),
    [
        (date(2024, 7, 14), date(2025, 12, 31), [("YEARLY", "2024"), ("YEARLY", "2025")]),
        (
            date(2026, 7, 14),
            date(2026, 8, 2),
            [("MONTHLY", "2026-07"), ("DAILY", "2026-08-01"), ("DAILY", "2026-08-02")],
        ),
    ],
)
async def test_buyout_uses_published_period_containing_first_release(monkeypatch, start, end, expected):
    totals, requests = await collect(
        monkeypatch,
        date(2026, 12, 2),
        history(start),
        end,
        lambda *_: report(_BUY, "app\tlifetime\tIA1\t1\t9.99\tUSD"),
    )
    assert totals == AppleSalesTotals(buyout_units=len(expected))
    assert sorted(requests) == sorted(("SALES", freq, day) for freq, day in expected)


@pytest.mark.parametrize("identity", ["app\t ", "app\t", "\tlifetime", "   \tlifetime"])
async def test_unidentifiable_purchase_cannot_establish_zero(monkeypatch, identity):
    first = date(2026, 11, 29)
    totals, _ = await collect(
        monkeypatch,
        date(2026, 12, 2),
        history(first),
        first,
        lambda *_: report(_BUY, identity + "\tIA1\t1\t9.99\tUSD"),
    )
    assert totals == AppleSalesTotals()


@pytest.mark.parametrize("bad", ["rate limit", "expired", "currency", "price", "sku", "units", "gzip"])
async def test_invalid_buyout_data_does_not_erase_complete_subscribers(monkeypatch, bad):
    first = date(2026, 11, 29)

    def reply(kind, freq, day):
        if kind == "SUBSCRIBER":
            return missing()
        if bad in ("expired", "rate limit"):
            return missing("The report is unavailable.", 429 if bad == "rate limit" else 404)
        if bad == "gzip":
            return httpx.Response(200, stream=httpx.ByteStream(b"truncated"))
        if bad == "sku":
            return report("Units\tCustomer Price", "1\t2")
        return report(
            _BUY,
            "app\tlifetime\tIA1\t"
            + {"currency": "1\t9\t?", "price": "1\tNaN\tUSD", "units": "2.1\t9\tUSD"}[bad],
        )

    totals, _ = await collect(monkeypatch, date(2026, 12, 2), history(first, first), first, reply)
    assert totals == _NO_SUBSCRIBERS


@pytest.mark.parametrize("row", ["123\t\t1\t2\tUSD\t", "123\t11\t1\t2\tUSD\tmaybe", "  \t11\t1\t2\tUSD\t"])
async def test_invalid_subscriber_data_preserves_buyout(monkeypatch, row):
    first = date(2026, 11, 29)
    totals, _ = await collect(
        monkeypatch,
        date(2026, 12, 2),
        history(first, first),
        first,
        lambda k, *_: report(_SUB, row) if k == "SUBSCRIBER" else missing(),
    )
    assert totals == AppleSalesTotals(buyout_units=0)


async def test_expired_history_inapplicable_categories_and_prelaunch(monkeypatch):
    today = date(2026, 12, 2)
    long_ago = date(2015, 1, 1)
    for config, end in [
        (history(long_ago, long_ago), date(2026, 1, 1)),
        (history(today, today), date(2026, 12, 1)),
        (history(date(2026, 1, 1), products=()), date(2026, 11, 30)),
        (history(date(2025, 11, 1), date(2025, 11, 1), ()), date(2026, 11, 30)),
        (history(date(2026, 1, 1), today, ()), date(2026, 11, 30)),
        (history(date(2026, 11, 1), date(2026, 11, 1)), today),
    ]:
        totals, requests = await collect(monkeypatch, today, config, end, lambda *_: missing())
        assert totals == AppleSalesTotals()
        assert not requests


@pytest.mark.parametrize("hang", ["SUBSCRIBER", "SALES", "cancel"])
async def test_slow_category_closes_downloads_and_preserves_completed_total(monkeypatch, hang):
    first, end = date(2026, 11, 24), date(2026, 11, 28)
    monkeypatch.setattr(sales, "_publication_day", lambda: date(2026, 12, 2))
    downloading = asyncio.Event()
    opened, closed = [], []

    class DelayedStream(httpx.AsyncByteStream):
        async def __aiter__(self):
            opened.append(self)
            downloading.set()
            await asyncio.Event().wait()
            yield b""

        async def aclose(self):
            closed.append(self)

    async def transport(request):
        if request.url.path == "/v1/apps/123":
            await asyncio.sleep(0)
            return httpx.Response(
                200, json={"data": {"type": "apps", "id": "123", "attributes": {"sku": "app"}}}
            )
        kind = request.url.params["filter[reportType]"]
        if kind == hang or hang == "cancel":
            return httpx.Response(200, stream=DelayedStream())
        if kind == "SUBSCRIBER":
            return missing()
        return report(_BUY, "app\tlifetime\tIA1\t2\t9.99\tUSD")

    async with httpx.AsyncClient(transport=httpx.MockTransport(transport)) as client:
        deadline = asyncio.get_running_loop().time() + (10 if hang == "cancel" else 0.2)
        task = asyncio.create_task(
            sales.collect_sales_totals(
                client,
                lambda: "token",
                "456",
                "123",
                history(first, first),
                end,
                deadline=deadline,
            )
        )
        await downloading.wait()
        if hang == "cancel":
            task.cancel()
            with pytest.raises(asyncio.CancelledError):
                await task
        else:
            expected = (
                AppleSalesTotals(buyout_units=10)
                if hang == "SUBSCRIBER"
                else _NO_SUBSCRIBERS
            )
            assert await task == expected
    assert opened and set(closed) == set(opened)
