"""Apple Downloads 和 Discovery Standard 的事件日、累计及来源覆盖证明。"""

import asyncio
from collections import defaultdict
from datetime import UTC, date, datetime, timedelta
from hashlib import sha256

from dwyeapi.logger import get_logger

from .metrics import DISCOVERY, DOWNLOADS, aggregate_reports
from .models import AnalyticsCollectionError

_DAY = timedelta(days=1)
_FINAL = 2 * _DAY
_HISTORY_START = date(2024, 1, 1)


def _latest(batches):
    """以事件日覆盖旧值。同处理日两个来源的冲突留为未知，之后的修正仍可消除冲突。"""
    days = {}
    for processing, counts in batches:
        for day, value in counts.items():
            previous = days.get(day)
            if previous is None or processing > previous[0]:
                days[day] = processing, value
            elif processing == previous[0] and previous[1] != value:
                days[day] = processing, None
    return days


def _snapshot_key(request, members):
    manifest = sha256("\n".join(sorted(members)).encode()).hexdigest()
    return f"snapshot:{request}:{manifest}"


def _total(records, start, end, final):
    covered, sources = set(), []
    members = defaultdict(set)
    for key in records:
        if key.startswith("member:"):
            _, request, instance = key.split(":")
            members[request].add(instance)
    complete_manifests = {_snapshot_key(request, ids) for request, ids in members.items()}
    snapshot_instances = {key for ids in members.values() for key in ids}
    for key, (processing, snapshot, counts) in records.items():
        if key.startswith(("member:", "pending:")) or (snapshot and key not in complete_manifests):
            continue
        if snapshot or key.startswith("window:"):
            first = start if snapshot else max(start, min(counts))
            last = min(end, processing - final)
            covered.update(first + i * _DAY for i in range((last - first).days + 1))
        else:
            sources.append((processing, counts))
            # An instance carrying yesterday's regular batch also covers the source-specific final partition.
            if key not in snapshot_instances and processing - _DAY in counts:
                covered.add(processing - final)
    days = _latest(sources)
    total = 0
    through = None
    for offset in range((end - start).days + 1):
        day = start + offset * _DAY
        latest = days.get(day)
        if day not in covered and (latest is None or latest[0] < day + final):
            break
        if latest is not None:
            if latest[1] is None:
                break
            total += latest[1]
        through = day
    return (through, total) if through else None


_METRICS = {DOWNLOADS: ("first_downloads", "redownloads"), DISCOVERY: ("impressions", "page_views")}
_PREFIX = {"first_downloads": "", "redownloads": "redownloads|", "impressions": "impressions|",
           "page_views": "page_views|"}


def _view(records, metric, evidence):
    prefix = _PREFIX[metric]
    view = {}
    for key, row in records.items():
        namespace, _, name = key.rpartition("|")
        source = evidence if name.startswith(("member:", "pending:")) else prefix
        if namespace == source.removesuffix("|"):
            view[name] = row
    return view


class EDownloadHistory:
    """采集 Apple Standard 历史事件。绑定 EAnalyticsStore 后，已读实例跨进程和 Apple 保留期保存。"""

    def __init__(self, client):
        self.client = client
        self.store = None
        self._records = {}
        self._locks = defaultdict(asyncio.Lock)

    async def _read(self, app_id, instance_id, processing, source, metrics):
        segments = await self.client._list(
            f"/v1/analyticsReportInstances/{instance_id}/segments", "analyticsReportSegments",
        )
        if not segments:
            return None
        counts = {metric: defaultdict(int) for metric in metrics}
        for segment in segments:
            raw = await self.client._download(segment["attributes"].get("url"))
            grouped = defaultdict(list)
            for row in self.client._rows(raw, source):
                try:
                    day = date.fromisoformat(row["Date"])
                except ValueError:
                    raise AnalyticsCollectionError("analytics_invalid_report") from None
                if day > processing or row["App Apple Identifier"] != app_id:
                    raise AnalyticsCollectionError("analytics_invalid_report")
                grouped[day].append(row)
            for day, rows in grouped.items():
                values = aggregate_reports(app_id, day, {source: rows}).metrics
                for metric in metrics:
                    value = values[metric].value
                    if value is None:
                        raise AnalyticsCollectionError("analytics_invalid_report")
                    counts[metric][day] += int(value)
        return counts

    async def _directory(self, app_id, sources):
        directory = {source: [] for source in sources}
        requests = await self.client._list(
            f"/v1/apps/{app_id}/analyticsReportRequests", "analyticsReportRequests",
        )
        for request in requests:
            if request["attributes"].get("accessType") not in ("ONE_TIME_SNAPSHOT", "ONGOING"):
                continue
            request_id = self.client._id(request)
            reports = await self.client._list(
                f"/v1/analyticsReportRequests/{request_id}/reports", "analyticsReports",
            )
            for source in sources:
                ids = [self.client._id(r) for r in reports if r["attributes"].get("name") == source]
                if ids:
                    directory[source].append((request_id, request["attributes"], ids))
        return directory

    async def _instances(self, report_ids):
        instances = {}
        for report_id in report_ids:
            entries = await self.client._list(
                f"/v1/analyticsReports/{report_id}/instances", "analyticsReportInstances",
                "&filter[granularity]=DAILY",
            )
            for entry in entries:
                attrs = entry["attributes"]
                if attrs.get("granularity") != "DAILY":
                    raise AnalyticsCollectionError("analytics_invalid_response")
                try:
                    processing = date.fromisoformat(attrs["processingDate"])
                except (KeyError, TypeError, ValueError):
                    raise AnalyticsCollectionError("analytics_invalid_response") from None
                instances[self.client._id(entry)] = processing
        return instances

    async def _sync(self, app_id, start, end, source, metrics, directory, records, persist, batch_size):
        evidence = "discovery|" if source == DISCOVERY else ""
        views = {metric: _view(records, metric, evidence) for metric in metrics}
        final = 3 * _DAY if source == DISCOVERY else _FINAL
        today = datetime.fromtimestamp(self.client._clock(), UTC).date()
        unavailable = set()

        async def save(metric, key, processing, snapshot, counts):
            prefix = evidence if metric is None else _PREFIX[metric]
            if prefix + key in records:
                return
            row = processing, snapshot, dict(counts)
            await persist(prefix + key, processing, snapshot, row[2])
            for view in (views.values() if metric is None else [views[metric]]):
                view[key] = row

        for request_id, attrs, report_ids in directory:
            instances = await self._instances(report_ids)
            snapshot = attrs["accessType"] == "ONE_TIME_SNAPSHOT"
            request_scope = sha256(request_id.encode()).hexdigest()[:32]
            member_prefix = f"member:{request_scope}:"
            pending = "pending:" + request_scope
            if snapshot:
                if not instances:
                    await save(None, pending, today, False, {})
                for key in instances:
                    await save(None, member_prefix + key, today, False, {})

            async def consume(key, processing):
                missing = [metric for metric, view in views.items() if key not in view]
                counts = await self._read(app_id, key, processing, source, missing)
                if counts is not None:
                    for metric in missing:
                        await save(metric, key, processing, False, counts[metric])

            unseen = [(k, p) for k, p in instances.items() if any(k not in view for view in views.values())]
            for index in range(0, len(unseen), batch_size):
                results = await asyncio.gather(
                    *(consume(*item) for item in unseen[index:index + batch_size]), return_exceptions=True,
                )
                for item, result in zip(unseen[index:index + batch_size], results, strict=True):
                    if isinstance(result, AnalyticsCollectionError) and len(metrics) > 1:
                        get_logger(__name__).warning(
                            "Apple acquisition unavailable app=%s source=%s reason=%s",
                            app_id, source, result.code,
                        )
                        unavailable.update(m for m, view in views.items() if item[0] not in view)
                    elif isinstance(result, BaseException):
                        raise result

            for metric, view in views.items():
                if not instances:
                    continue
                if not instances.keys() <= view.keys():
                    if not snapshot:
                        unavailable.add(metric)
                    continue
                if not snapshot:
                    if attrs.get("stoppedDueToInactivity") is not False:
                        continue
                    prefix = f"window:{request_id}:"
                    anchors = [min(counts) for k, (_, _, counts) in view.items() if k.startswith(prefix)]
                    first = max(today - 34 * _DAY, min([*anchors, *instances.values()]))
                    processing = max(instances.values())
                    if first <= processing - final:
                        await save(metric, prefix + processing.isoformat(), processing, False, {first: 0})
                    continue
                members = {k.removeprefix(member_prefix): seen for k, (seen, _, _) in view.items()
                           if k.startswith(member_prefix)}
                marker = _snapshot_key(request_scope, members)
                if marker in view or not members.keys() <= view.keys():
                    continue
                # A sparse absence needs the fully consumed manifest and a pre-generation observation.
                pending_since = view[pending][0] if pending in view else None
                if (pending_since is not None and today - pending_since < 35 * _DAY
                        and min(view[k][0] for k in members) >= pending_since
                        and today - max(members.values()) > _FINAL):
                    await save(metric, marker, max(view[k][0] for k in members), True, {})
        return {metric: total for metric, view in views.items()
                if metric not in unavailable and (total := _total(view, start, end, final)) is not None}

    async def _collect(self, issuer, app_id, start, end, sources, deadline):
        if start < _HISTORY_START or start > end:
            return {}
        async with asyncio.timeout_at(deadline) as timer, self._locks[app_id]:
            records = (await self.store.load_download_history(issuer, app_id) if self.store is not None
                       else self._records.setdefault(app_id, {}))
            # 0.8 reads every non-marker in the real app scope as first downloads.
            companion = app_id + "/acquisition"
            if self.store is not None and DISCOVERY in sources:
                records.update(await self.store.load_download_history(issuer, companion))
            directory = await self._directory(app_id, sources)
            # Reserve capacity for each source so a slow batch cannot starve the other report.
            batch_size = 4 // len(sources)

            async def persist(key, processing, snapshot, counts):
                if self.store is not None:
                    scope = companion if "|" in key else app_id
                    await self.store.save_download_instance(issuer, scope, key, processing, snapshot, counts)
                records[key] = processing, snapshot, counts

            async def collect_source(source):
                try:
                    async with asyncio.timeout_at(deadline):
                        return await self._sync(
                            app_id, start, end, source, sources[source], directory[source],
                            records, persist, batch_size,
                        )
                except (AnalyticsCollectionError, TimeoutError) as error:
                    if len(sources) == 1:
                        raise
                    reason = error.code if isinstance(error, AnalyticsCollectionError) else "timeout"
                    get_logger(__name__).warning("Apple acquisition unavailable app=%s source=%s reason=%s",
                                                 app_id, source, reason)
                    return {}

            # Directory/lock share a deadline; once reports are independent, keep any completed source.
            timer.reschedule(None)
            results = await asyncio.gather(*(collect_source(source) for source in sources))
            return {key: value for result in results for key, value in result.items()}

    async def as_of(self, issuer, app_id, start, end, *, deadline=None):
        """返回各指标自上架以来连续覆盖的最后 UTC 日期与累计，日期不晚于 end。"""
        return await self._collect(issuer, app_id, start, end, _METRICS, deadline)

    async def total(self, issuer, app_id, start, end):
        """旧入口仅读取 Downloads；缺少连续覆盖或尚未定稿时返回 None。"""
        totals = await self._collect(issuer, app_id, start, end, {DOWNLOADS: ("first_downloads",)}, None)
        result = totals.get("first_downloads")
        return result[1] if result and result[0] == end else None
