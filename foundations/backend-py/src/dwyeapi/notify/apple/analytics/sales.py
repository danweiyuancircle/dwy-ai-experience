"""Read-only Sales and Trends totals. Subscriber identifiers live only for one collection."""

import asyncio
import calendar
import csv
import gzip
import io
import json
import re
import zlib
from collections.abc import Callable
from datetime import date, datetime, timedelta
from decimal import Decimal
from itertools import islice
from zoneinfo import ZoneInfo

import httpx
from dwyeapi.logger import get_logger

from .metrics import subscription_duration
from .models import AppleSalesTotals, SalesHistoryConfig

_BASE = "https://api.appstoreconnect.apple.com/v1"
_DAY = timedelta(days=1)
_BUY_FIELDS = {
    "Parent Identifier",
    "SKU",
    "Product Type Identifier",
    "Units",
    "Customer Price",
    "Customer Currency",
}
_BUY_TYPES = {"IA1", "IA1-M", "FI1"}
_SUB_FIELDS = {"App Apple ID", "Subscriber ID", "Refund", "Units", "Customer Price", "Customer Currency"}
_MAX_GZIP = 16 * 1024 * 1024
_MAX_TSV = 64 * 1024 * 1024
_CONCURRENCY = 4


class _Unavailable(ValueError):
    pass


def _publication_day():
    # Apple generally publishes by 08:00 Pacific; an early no-sales 404 cannot establish zero.
    return (datetime.now(ZoneInfo("America/Los_Angeles")) - timedelta(hours=8)).date()


def _periods(start, end, publication_day, *, daily_only):
    day = start
    while day <= end:
        last = day
        frequency, key, lag, years = "DAILY", day.isoformat(), 1, 1
        # The first release has no earlier sales, so its containing month/year needs no prorating.
        if not daily_only and (day == start or day.day == 1):
            year_end = date(day.year, 12, 31)
            month_end = date(day.year, day.month, calendar.monthrange(day.year, day.month)[1])
            if (
                (day == start or day.month == 1)
                and year_end <= end
                and year_end + 6 * _DAY <= publication_day
            ):
                frequency, key, last, lag, years = "YEARLY", str(day.year), year_end, 6, 10
            elif month_end <= end and month_end + 5 * _DAY <= publication_day:
                frequency, key, last, lag = "MONTHLY", day.strftime("%Y-%m"), month_end, 5
        available = last + lag * _DAY
        expiry_year = available.year + years
        expiry = available.replace(
            year=expiry_year,
            day=min(
                available.day,
                calendar.monthrange(expiry_year, available.month)[1],
            ),
        )
        if not available <= publication_day < expiry:
            raise _Unavailable("report_outside_availability")
        yield frequency, key
        day = last + _DAY


async def _get(client, token, path, params, *, report):
    async with client.stream(
        "GET",
        _BASE + path,
        params=params,
        follow_redirects=False,
        headers={
            "Authorization": f"Bearer {token()}",
            "Accept": "application/a-gzip" if report else "application/json",
            "Accept-Encoding": "identity",
        },
    ) as response:
        if response.status_code != 200 and not (report and response.status_code == 404):
            raise _Unavailable(f"http_{response.status_code}")
        limit = _MAX_GZIP if report and response.status_code == 200 else 64 * 1024
        data = bytearray()
        # Consume the wire representation: Apple may also label the gzip file as Content-Encoding gzip.
        chunks = response.aiter_bytes() if response.is_stream_consumed else response.aiter_raw()
        async for chunk in chunks:
            if len(data) + len(chunk) > limit:
                raise _Unavailable("response_too_large")
            data.extend(chunk)
        if response.status_code == 404:
            errors = json.loads(data).get("errors")
            if (
                isinstance(errors, list)
                and errors
                and all(
                    isinstance(error, dict)
                    and error.get("detail") == "There were no sales for the date specified."
                    for error in errors
                )
            ):
                return None
            raise _Unavailable("report_missing")
        return data


def _rows(data, required):
    with gzip.GzipFile(fileobj=io.BytesIO(data)) as compressed:
        raw = compressed.read(_MAX_TSV + 1)
    if len(raw) > _MAX_TSV:
        raise _Unavailable("tsv_too_large")
    reader = csv.DictReader(io.StringIO(raw.decode("utf-8-sig")), delimiter="\t", strict=True)
    names = reader.fieldnames or []
    if not required.issubset(names) or len(names) != len(set(names)):
        raise _Unavailable("invalid_columns")
    for row in reader:
        if None in row or any(row[name] is None for name in required):
            raise _Unavailable("invalid_row")
        yield row


def _number(value):
    if len(value) > 32 or not re.fullmatch(r"-?[0-9]+(?:\.[0-9]+)?", value):
        raise _Unavailable("invalid_amount")
    return Decimal(value)


def _paid_units(row):
    units, price = _number(row["Units"]), _number(row["Customer Price"])
    if units != units.to_integral_value():
        raise _Unavailable("invalid_units")
    if units <= 0 or price <= 0:
        return 0
    if not re.fullmatch(r"[A-Z]{3}", row["Customer Currency"]):
        raise _Unavailable("invalid_currency")
    return int(units)


def _buyouts(rows, sku, products):
    total = 0
    for row in rows:
        if not row["SKU"].strip():
            raise _Unavailable("missing_product_sku")
        if row["SKU"] in products:
            if not row["Parent Identifier"].strip():
                raise _Unavailable("missing_parent_sku")
            if row["Parent Identifier"] == sku:
                product_type = row["Product Type Identifier"].strip()
                if not product_type:
                    raise _Unavailable("missing_product_type")
                if product_type in _BUY_TYPES:
                    total += _paid_units(row)
    return total


def _record_subscribers(rows, app_id, report_day, end, latest):
    for row in rows:
        if not row["App Apple ID"].strip():
            raise _Unavailable("missing_parent_id")
        if row["App Apple ID"] != app_id or row["Refund"] == "Yes":
            continue
        if row["Refund"]:
            raise _Unavailable("invalid_refund")
        if not _paid_units(row):
            continue
        identifier = row["Subscriber ID"]
        if not re.fullmatch(r"[0-9]+", identifier):
            raise _Unavailable("missing_subscriber_id")
        try:
            event_day = date.fromisoformat(row.get("Event Date") or "")
        except ValueError:
            # 已发布的日报证明曾付费；缺少事件日时，只能确定它最迟发生在报表日。
            event_day, duration = report_day, None
        else:
            if event_day > end:
                continue
            duration = subscription_duration(row.get("Standard Subscription Duration"))
        previous = latest.get(identifier)
        if previous is None or event_day > previous[0]:
            latest[identifier] = event_day, duration
        elif event_day == previous[0] and duration != previous[1]:
            # 同日只有日期精度，文件内的行序不能证明升级的先后。
            latest[identifier] = event_day, None


async def collect_sales_totals(
    client: httpx.AsyncClient,
    token: Callable[[], str],
    vendor_number: str,
    app_id: str,
    history: SalesHistoryConfig,
    end: date,
    *,
    deadline: float | None = None,
) -> AppleSalesTotals:
    """按 Apple 日期累计至 end（含）。客户端归调用方；deadline 是事件循环绝对时间，分类独立超时。"""
    available = _publication_day()
    if end >= available or end < history.start_date:
        return AppleSalesTotals()
    limit = asyncio.Semaphore(_CONCURRENCY)
    # A stalled category must leave a connection for the other one until the shared deadline.
    both = (
        history.buyout_product_ids
        and history.subscription_start_date is not None
        and end >= history.subscription_start_date
    )
    batch_size = _CONCURRENCY - 1 if both else _CONCURRENCY

    async def category(subscriptions):
        start = history.subscription_start_date if subscriptions else history.start_date
        if start is None or end < start or (not subscriptions and not history.buyout_product_ids):
            return None
        report_type = "SUBSCRIBER" if subscriptions else "SALES"
        try:
            # Preflight every period before issuing requests. An expired first day loses lifetime coverage.
            periods = iter(list(_periods(start, end, available, daily_only=subscriptions)))
            sku = None
            if not subscriptions:
                async with limit:
                    data = await _get(client, token, f"/apps/{app_id}", {"fields[apps]": "sku"}, report=False)
                app = json.loads(data)["data"]
                sku = app["attributes"]["sku"]
                if (
                    app["id"] != app_id
                    or app["type"] != "apps"
                    or not isinstance(sku, str)
                    or not sku.strip()
                ):
                    raise _Unavailable("invalid_app_sku")

            latest = {}

            async def fetch(frequency, key):
                async with limit:
                    data = await _get(
                        client,
                        token,
                        "/salesReports",
                        {
                            "filter[vendorNumber]": vendor_number,
                            "filter[frequency]": frequency,
                            "filter[reportType]": report_type,
                            "filter[reportDate]": key,
                            "filter[reportSubType]": "DETAILED" if subscriptions else "SUMMARY",
                            "filter[version]": "1_3" if subscriptions else "1_0",
                        },
                        report=True,
                    )
                if data is not None:
                    if not subscriptions:
                        return _buyouts(_rows(data, _BUY_FIELDS), sku, history.buyout_product_ids)
                    _record_subscribers(
                        _rows(data, _SUB_FIELDS), app_id, date.fromisoformat(key), end, latest,
                    )

            total = 0
            while batch := list(islice(periods, batch_size)):
                # Join the batch even on error; no abandoned HTTP requests after returning an unknown total.
                for result in await asyncio.gather(*(fetch(*item) for item in batch), return_exceptions=True):
                    if isinstance(result, BaseException):
                        raise result
                    if result is not None:
                        total += result
            if not subscriptions:
                return total
            counts = {"month": 0, "year": 0, "other": 0}
            for _, duration in latest.values():
                if duration is None:
                    return len(latest), None
                counts[duration] += 1
            return len(latest), counts
        except (
            httpx.HTTPError,
            ValueError,
            TypeError,
            KeyError,
            AttributeError,
            OSError,
            EOFError,
            zlib.error,
            csv.Error,
            RecursionError,
        ) as exc:
            reason = str(exc) if isinstance(exc, _Unavailable) else type(exc).__name__
            get_logger(__name__).warning(
                "Apple sales totals unavailable app=%s type=%s reason=%s", app_id, report_type, reason
            )
            return None

    async def collect(subscriptions):
        try:
            async with asyncio.timeout_at(deadline):
                return await category(subscriptions)
        except TimeoutError:
            get_logger(__name__).warning(
                "Apple sales totals timed out app=%s type=%s",
                app_id,
                "SUBSCRIBER" if subscriptions else "SALES",
            )
            return None

    buyout, subscribers = await asyncio.gather(collect(False), collect(True))
    if subscribers is None:
        return AppleSalesTotals(buyout_units=buyout)
    count, breakdown = subscribers
    return AppleSalesTotals(
        buyout_units=buyout, paid_subscribers=count, paid_subscribers_by_duration=breakdown,
    )
