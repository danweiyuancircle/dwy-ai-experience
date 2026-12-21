"""Bounded official Analytics Reports discovery and unsigned gzip TSV downloads."""

import asyncio
import csv
import gzip
import io
import json
import re
import time
import zlib
from collections.abc import Callable
from datetime import date
from urllib.parse import urljoin, urlsplit
from uuid import uuid4

import httpx
from dwyeapi.logger import get_logger

from .._asc import asc_private_key, asc_token
from .download_history import EDownloadHistory
from .metrics import DISCOVERY, DOWNLOADS, EVENTS, PURCHASES, REPORT_NAMES, STATE, aggregate_reports
from .models import AnalyticsCollectionError, AppleAnalyticsConfig, AppleBusinessSnapshot, AppleSalesTotals
from .sales import collect_sales_totals

_ORIGIN = "https://api.appstoreconnect.apple.com"
_MAX_PAGE_BYTES = 2 * 1024 * 1024
_MAX_PAGES = 100
_MAX_DOWNLOAD_BYTES = 16 * 1024 * 1024
_MAX_TSV_BYTES = 64 * 1024 * 1024
_MAX_ROWS = 200000
_MAX_SEGMENTS = 256
_MAX_INSTANCES = 64
_MAX_COLLECTION_BYTES = 128 * 1024 * 1024
_ID = re.compile(r"^[A-Za-z0-9_-]{1,128}$")
_REQUIRED = {
    DOWNLOADS: {"Download Type", "Counts", "Territory", "Source Type"},
    DISCOVERY: {"Event", "Page Type", "Counts"},
    PURCHASES: {"Purchases", "Sales in USD", "Proceeds in USD", "Territory"},
    STATE: {"State Metric", "Counts"},
    EVENTS: {"Event Grouping", "Event Sub Type", "Counts"},
}


class EAppleAnalyticsClient:
    """Injected HTTP resources remain host-owned; collect never requests report creation."""

    def __init__(
        self,
        config: AppleAnalyticsConfig,
        *,
        client: httpx.AsyncClient | None = None,
        clock: Callable[[], float] = time.time,
    ):
        self._config, self._clock = config, clock
        self._download_history = EDownloadHistory(self)
        self._owns_client = client is None
        try:
            self._key = asc_private_key(config.private_key)
        except ValueError:
            raise AnalyticsCollectionError("analytics_invalid_credentials") from None
        self._client = (
            client
            if client is not None
            else httpx.AsyncClient(timeout=20, follow_redirects=False, trust_env=False)
        )

    def _app(self, app_id: str) -> None:
        if app_id not in self._config.apps:
            raise AnalyticsCollectionError("analytics_unknown_app")

    async def collect_buyouts(self, app_id: str, start: date, end: date, *, deadline: float) -> int | None:
        """仅统计指定 PT 区间内的正价买断，不查询订阅历史。"""
        self._app(app_id)
        history = self._config.apps[app_id].sales_history
        if history is None or not history.buyout_product_ids or not self._config.vendor_number:
            return None
        if end < history.start_date:
            return None
        window = history.model_copy(update={
            "start_date": max(start, history.start_date), "subscription_start_date": None,
        })
        totals = await collect_sales_totals(
            self._client, lambda: asc_token(self._config, self._key, self._clock),
            self._config.vendor_number, app_id, window, end, deadline=deadline,
        )
        return totals.buyout_units

    async def collect_sales_totals(
        self, app_id: str, end: date, *, deadline: float | None = None,
    ) -> AppleSalesTotals:
        """读取截至太平洋日期的官方销售累计。deadline 使用事件循环单调时钟的绝对时间。"""
        self._app(app_id)
        history = self._config.apps[app_id].sales_history
        if history is None or self._config.vendor_number is None:
            raise AnalyticsCollectionError("analytics_sales_not_configured")
        return await collect_sales_totals(
            self._client, lambda: asc_token(self._config, self._key, self._clock),
            self._config.vendor_number, app_id, history, end, deadline=deadline,
        )

    def bind_download_history(self, store) -> None:
        """在采集开始前绑定宿主的 Apple 下载归档；实例到期后仍可应用新修正。"""
        self._download_history.store = store

    async def collect_acquisition_totals_as_of(
        self, app_id: str, end: date, *, deadline: float | None = None,
    ) -> dict[str, tuple[date, int]]:
        """返回各项上架累计及其实际 UTC 截止日期。deadline 为事件循环的单调时钟。"""
        self._app(app_id)
        history = self._config.apps[app_id].sales_history
        if history is None:
            return {}
        try:
            return await self._download_history.as_of(
                self._config.issuer_id, app_id, history.start_date, end, deadline=deadline,
            )
        except (AnalyticsCollectionError, TimeoutError) as error:
            reason = error.code if isinstance(error, AnalyticsCollectionError) else "timeout"
            get_logger(__name__).warning("Apple acquisition unavailable app=%s reason=%s", app_id, reason)
            return {}

    async def collect_first_downloads_total(
        self, app_id: str, end: date, *, deadline: float | None = None,
    ) -> int | None:
        """从首次上架至 UTC end（含）累计首次下载。deadline 使用事件循环的单调时钟。"""
        self._app(app_id)
        history = self._config.apps[app_id].sales_history
        if history is None:
            return None
        try:
            async with asyncio.timeout_at(deadline):
                return await self._download_history.total(
                    self._config.issuer_id, app_id, history.start_date, end,
                )
        except (AnalyticsCollectionError, TimeoutError) as error:
            reason = error.code if isinstance(error, AnalyticsCollectionError) else "timeout"
            get_logger(__name__).warning(
                "Apple download history unavailable app=%s reason=%s", app_id, reason,
            )
            return None

    @staticmethod
    def _id(item: dict) -> str:
        value = item.get("id")
        if not isinstance(value, str) or not _ID.fullmatch(value):
            raise AnalyticsCollectionError("analytics_invalid_response")
        return value

    @staticmethod
    def _next(value: object, path: str) -> str | None:
        if value is None:
            return None
        try:
            if not isinstance(value, str) or not 1 <= len(value) <= 4096 or any(ord(c) < 33 for c in value):
                raise ValueError
            url = urljoin(_ORIGIN + path, value)
            parts = urlsplit(url)
            if (
                parts.scheme != "https"
                or parts.netloc not in {"api.appstoreconnect.apple.com", "api.appstoreconnect.apple.com:443"}
                or parts.path != path
                or parts.fragment
                or "#" in value
            ):
                raise ValueError
            return url
        except (ValueError, TypeError):
            raise AnalyticsCollectionError("analytics_invalid_pagination") from None

    async def _request(self, method: str, url: str, body: dict | None = None) -> dict:
        request_id = uuid4().hex[:12]
        # GET 瞬断只重读当前请求；POST 可能已生效，不重放，退避仍受整轮 240 秒预算约束。
        for attempt in range(3):
            try:
                return await self._request_once(method, url, body, request_id, attempt + 1)
            except (httpx.TimeoutException, httpx.NetworkError, httpx.RemoteProtocolError):
                if method != "GET" or attempt == 2:
                    raise AnalyticsCollectionError("analytics_request_error") from None
                await asyncio.sleep(attempt + 1)
            except httpx.HTTPError:
                raise AnalyticsCollectionError("analytics_request_error") from None

    async def _request_once(
        self,
        method: str,
        url: str,
        body: dict | None,
        request_id: str,
        attempt: int,
    ) -> dict:
        started = time.monotonic()
        phase, status, outcome, error_type = "request", 0, "failed", "none"
        operation = urlsplit(url).path.rsplit("/", 1)[-1]
        if operation not in {"analyticsReportRequests", "reports", "instances", "segments"}:
            operation = "other"

        async def trace(event: str, _info: dict) -> None:
            nonlocal phase
            # trace 参数含请求头、连接和异常正文；只取固定阶段名，关闭连接不覆盖失败现场。
            name = event.rsplit(".", 2)[-2]
            if name in {
                "connect_tcp",
                "start_tls",
                "send_request_headers",
                "send_request_body",
                "receive_response_headers",
                "receive_response",
                "receive_response_body",
            }:
                phase = name

        try:
            token = asc_token(self._config, self._key, self._clock)
            async with self._client.stream(
                method,
                url,
                json=body,
                headers={"Authorization": "Bearer " + token, "Accept": "application/json"},
                follow_redirects=False,
                timeout=20,
                extensions={"trace": trace},
            ) as response:
                status = response.status_code
                if response.status_code not in ({201} if method == "POST" else {200}):
                    raise AnalyticsCollectionError("analytics_http_error")
                phase = "receive_response_body"
                content = bytearray()
                async for chunk in response.aiter_bytes():
                    if len(content) + len(chunk) > _MAX_PAGE_BYTES:
                        raise AnalyticsCollectionError("analytics_response_too_large")
                    content.extend(chunk)
            phase = "decode_json"
            payload = json.loads(content)
            if not isinstance(payload, dict) or "errors" in payload:
                raise ValueError
            outcome = "success"
            return payload
        except asyncio.CancelledError:
            outcome, error_type = "cancelled", "CancelledError"
            raise
        except (AnalyticsCollectionError, httpx.HTTPError) as error:
            error_type = type(error).__name__
            raise
        except (ValueError, TypeError, UnicodeError, RecursionError) as error:
            error_type = type(error).__name__
            raise AnalyticsCollectionError("analytics_invalid_response") from None
        finally:
            get_logger(__name__).info(
                "Apple analytics request request_id=%s operation=%s method=%s attempt=%d "
                "phase=%s status=%d outcome=%s error_type=%s elapsed_ms=%d timeout_seconds=20",
                request_id,
                operation,
                method,
                attempt,
                phase,
                status,
                outcome,
                error_type,
                int((time.monotonic() - started) * 1000),
            )

    async def _list(self, path: str, resource: str, query: str = "") -> list[dict]:
        url = _ORIGIN + path + "?limit=200" + query
        seen, ids, result = set(), set(), []
        expected = None
        while url:
            if url in seen or len(seen) >= _MAX_PAGES:
                raise AnalyticsCollectionError("analytics_invalid_pagination")
            seen.add(url)
            payload = await self._request("GET", url)
            try:
                items, links = payload["data"], payload["links"]
                if not isinstance(items, list) or len(items) > 200 or not isinstance(links, dict):
                    raise ValueError
                total = payload.get("meta", {}).get("paging", {}).get("total")
                if total is not None:
                    if type(total) is not int or total < 0 or expected is not None and total != expected:
                        raise ValueError
                    expected = total
                for item in items:
                    if (
                        not isinstance(item, dict)
                        or item.get("type") != resource
                        or not isinstance(item.get("attributes"), dict)
                    ):
                        raise ValueError
                    identity = self._id(item)
                    if identity in ids:
                        raise ValueError
                    ids.add(identity)
                    result.append(item)
                url = self._next(links.get("next"), path)
                if (
                    url
                    and not items
                    or expected is not None
                    and len(result) > expected
                    or url is None
                    and expected is not None
                    and len(result) != expected
                    or payload.get("meta", {}).get("paging", {}).get("nextCursor")
                    and not url
                ):
                    raise ValueError
            except (KeyError, TypeError, ValueError, AttributeError):
                raise AnalyticsCollectionError("analytics_invalid_response") from None
        return result

    async def _requests(self, app_id: str) -> list[dict]:
        self._app(app_id)
        items = await self._list(
            f"/v1/apps/{app_id}/analyticsReportRequests",
            "analyticsReportRequests",
            "&filter[accessType]=ONGOING",
        )
        return [
            item
            for item in items
            if item.get("attributes", {}).get("accessType") == "ONGOING"
            and item["attributes"].get("stoppedDueToInactivity") is False
        ]

    async def initialize(self, app_id: str) -> str:
        """Explicit privileged bootstrap, idempotent while an ONGOING request is active."""
        existing = await self._requests(app_id)
        if existing:
            return self._id(existing[0])
        payload = await self._request(
            "POST",
            _ORIGIN + "/v1/analyticsReportRequests",
            {
                "data": {
                    "type": "analyticsReportRequests",
                    "attributes": {"accessType": "ONGOING"},
                    "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
                }
            },
        )
        item = payload.get("data")
        if not isinstance(item, dict) or item.get("type") != "analyticsReportRequests":
            raise AnalyticsCollectionError("analytics_invalid_response")
        return self._id(item)

    async def _download(self, url: object) -> bytes:
        try:
            if not isinstance(url, str) or not 1 <= len(url) <= 16384 or any(ord(c) < 33 for c in url):
                raise ValueError
            parts = urlsplit(url)
            host = parts.hostname or ""
            apple = host.endswith((".apple.com", ".mzstatic.com"))
            s3 = re.fullmatch(r"asp-[a-z0-9-]+\.s3(?:\.[a-z0-9-]+)?\.amazonaws\.com", host)
            if (
                parts.scheme != "https"
                or not (apple or s3)
                or parts.username
                or parts.password
                or parts.port not in (None, 443)
                or parts.fragment
            ):
                raise ValueError
        except (ValueError, TypeError):
            raise AnalyticsCollectionError("analytics_invalid_download") from None
        try:
            # Build a fresh request to exclude an injected client's default bearer headers/cookies.
            request = httpx.Request("GET", url, headers={"Accept": "application/octet-stream"})
            response = await self._client.send(request, stream=True, follow_redirects=False, auth=None)
            try:
                if response.status_code != 200:
                    raise AnalyticsCollectionError("analytics_download_error")
                compressed = bytearray()
                async for chunk in response.aiter_raw():
                    if len(compressed) + len(chunk) > _MAX_DOWNLOAD_BYTES:
                        raise AnalyticsCollectionError("analytics_download_too_large")
                    compressed.extend(chunk)
            finally:
                await response.aclose()
            with gzip.GzipFile(fileobj=io.BytesIO(compressed)) as zipped:
                raw = zipped.read(_MAX_TSV_BYTES + 1)
            if len(raw) > _MAX_TSV_BYTES:
                raise AnalyticsCollectionError("analytics_report_too_large")
            return raw
        except AnalyticsCollectionError:
            raise
        except (httpx.HTTPError, httpx.StreamError, OSError, EOFError, ValueError, zlib.error):
            raise AnalyticsCollectionError("analytics_download_error") from None

    @staticmethod
    def _rows(raw: bytes, source: str) -> list[dict[str, str]]:
        try:
            reader = csv.DictReader(io.StringIO(raw.decode("utf-8-sig")), delimiter="\t", strict=True)
            columns = reader.fieldnames
            if source == EVENTS and columns:
                # 实际下载列名与文档不同；统一后检查重名，不能掩盖歧义列。
                aliases = {"Event Group": "Event Grouping", "Event Name": "Event Sub Type"}
                columns = [aliases.get(column, column) for column in columns]
                reader.fieldnames = columns
            required = _REQUIRED[source] | {
                "App Apple Identifier",
                "Event Date" if source == EVENTS else "Date",
            }
            if (
                not columns
                or len(columns) > 128
                or len(columns) != len(set(columns))
                or not required.issubset(columns)
            ):
                raise ValueError
            rows = []
            for row in reader:
                if (
                    len(rows) >= _MAX_ROWS
                    or None in row
                    or None in row.values()
                    or any(len(v) > 32768 or "\x00" in v for v in row.values())
                ):
                    raise ValueError
                rows.append(row)
            return rows
        except (UnicodeError, csv.Error, ValueError, TypeError):
            raise AnalyticsCollectionError("analytics_invalid_report") from None

    async def collect(self, app_id: str, report_date: date) -> AppleBusinessSnapshot:
        """Latest processing instance replaces each report date across all of its segments."""
        return await self._collect(app_id, report_date, "DAILY", REPORT_NAMES)

    async def collect_revenue(self, app_id: str, start: date, period: str) -> AppleBusinessSnapshot:
        """Read Apple's complete ISO week or calendar month starting on UTC date start."""
        granularity = {"weekly": "WEEKLY", "monthly": "MONTHLY"}[period]
        return await self._collect(app_id, start, granularity, (PURCHASES,))

    async def _collect(self, app_id, report_date, granularity, sources):
        requests = await self._requests(app_id)
        if not requests:
            return aggregate_reports(
                app_id,
                report_date,
                {},
                pending=sources,
                notes=("ONGOING report request is not active; initialize explicitly",),
            )
        reports, selected, pending = [], {}, []
        for item in requests:
            reports.extend(
                await self._list(f"/v1/analyticsReportRequests/{self._id(item)}/reports", "analyticsReports")
            )
        segment_count, collection_bytes = 0, 0
        for report in reports:
            source = report.get("attributes", {}).get("name")
            if source not in sources:
                continue
            instances = await self._list(
                f"/v1/analyticsReports/{self._id(report)}/instances",
                "analyticsReportInstances",
                f"&filter[granularity]={granularity}",
            )
            relevant = []
            try:
                for instance in instances:
                    attrs = instance["attributes"]
                    processing = date.fromisoformat(attrs["processingDate"])
                    if attrs["granularity"] == granularity and processing >= report_date:
                        relevant.append((processing, self._id(instance)))
            except (KeyError, ValueError, TypeError):
                raise AnalyticsCollectionError("analytics_invalid_response") from None
            if len(relevant) > _MAX_INSTANCES:
                raise AnalyticsCollectionError("analytics_collection_limit")
            if not relevant:
                pending.append(source)
            for processing, identity in sorted(relevant):
                segments = await self._list(
                    f"/v1/analyticsReportInstances/{identity}/segments", "analyticsReportSegments"
                )
                segment_count += len(segments)
                if segment_count > _MAX_SEGMENTS:
                    raise AnalyticsCollectionError("analytics_collection_limit")
                rows = []
                for segment in segments:
                    raw = await self._download(segment.get("attributes", {}).get("url"))
                    collection_bytes += len(raw)
                    if collection_bytes > _MAX_COLLECTION_BYTES:
                        raise AnalyticsCollectionError("analytics_collection_limit")
                    rows.extend(self._rows(raw, source))
                    if len(rows) > _MAX_ROWS:
                        raise AnalyticsCollectionError("analytics_collection_limit")
                day_field = "Event Date" if source == EVENTS else "Date"
                matching = [r for r in rows if r[day_field] == report_date.isoformat()]
                if matching and (source not in selected or processing > selected[source][0]):
                    selected[source] = processing, matching
        data = {source: version[1] for source, version in selected.items()}
        return aggregate_reports(app_id, report_date, data, pending=tuple(pending))

    async def aclose(self) -> None:
        if self._owns_client:
            await self._client.aclose()
