"""App Downloads Standard 的已定稿事件日。归档只保存 Apple 日期、首次下载数及覆盖证明。"""

import asyncio
from collections import defaultdict
from datetime import UTC, date, datetime, timedelta
from hashlib import sha256

from .metrics import DOWNLOADS, aggregate_reports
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


def _total(records, start, end):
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
            last = min(end, processing - _FINAL)
            covered.update(first + i * _DAY for i in range((last - first).days + 1))
        else:
            sources.append((processing, counts))
            # An instance carrying yesterday's regular batch also covers the final partition for P-2.
            if key not in snapshot_instances and processing - _DAY in counts:
                covered.add(processing - _FINAL)
    days = _latest(sources)
    total = 0
    for offset in range((end - start).days + 1):
        day = start + offset * _DAY
        latest = days.get(day)
        if day not in covered and (latest is None or latest[0] < day + _FINAL):
            return None
        if latest is not None:
            if latest[1] is None:
                return None
            total += latest[1]
    return total


class DownloadHistory:
    """单个 Apple 客户端的历史采集器。宿主可绑定 AnalyticsStore 跨进程保存已消费的实例。"""

    def __init__(self, client):
        self.client = client
        self.store = None
        self._records = {}
        self._locks = defaultdict(asyncio.Lock)

    async def _read(self, app_id, instance_id, processing):
        segments = await self.client._list(
            f"/v1/analyticsReportInstances/{instance_id}/segments", "analyticsReportSegments",
        )
        if not segments:
            return None
        counts = defaultdict(int)
        for segment in segments:
            raw = await self.client._download(segment["attributes"].get("url"))
            grouped = defaultdict(list)
            for row in self.client._rows(raw, DOWNLOADS):
                try:
                    day = date.fromisoformat(row["Date"])
                except ValueError:
                    raise AnalyticsCollectionError("analytics_invalid_report") from None
                if day > processing or row["App Apple Identifier"] != app_id:
                    raise AnalyticsCollectionError("analytics_invalid_report")
                grouped[day].append(row)
            for day, rows in grouped.items():
                value = aggregate_reports(app_id, day, {DOWNLOADS: rows}).metrics["first_downloads"]
                if value.value is None:
                    raise AnalyticsCollectionError("analytics_invalid_report")
                counts[day] += int(value.value)
        return dict(counts)

    async def total(self, issuer, app_id, start, end):
        """计算指定 UTC 日期闭区间；缺少连续覆盖或包含尚未定稿的数据时返回 None。"""
        if start < _HISTORY_START or start > end:
            return None
        async with self._locks[app_id]:
            records = (await self.store.load_download_history(issuer, app_id) if self.store is not None
                       else self._records.setdefault(app_id, {}))
            today = datetime.fromtimestamp(self.client._clock(), UTC).date()

            async def save(key, processing, snapshot, counts):
                if self.store is not None:
                    await self.store.save_download_instance(issuer, app_id, key, processing, snapshot, counts)
                records[key] = processing, snapshot, counts

            requests = await self.client._list(
                f"/v1/apps/{app_id}/analyticsReportRequests", "analyticsReportRequests",
            )
            for request in requests:
                request_id = self.client._id(request)
                kind = request["attributes"].get("accessType")
                if kind not in ("ONE_TIME_SNAPSHOT", "ONGOING"):
                    continue
                reports = await self.client._list(
                    f"/v1/analyticsReportRequests/{request_id}/reports", "analyticsReports",
                )
                instances = {}
                has_report = False
                for report in reports:
                    if report["attributes"].get("name") != DOWNLOADS:
                        continue
                    has_report = True
                    entries = await self.client._list(
                        f"/v1/analyticsReports/{self.client._id(report)}/instances",
                        "analyticsReportInstances", "&filter[granularity]=DAILY",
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

                # Remember every snapshot member before downloading: a pending segment may expire on Apple.
                # A manifest assembled only from the remaining instances cannot prove historical zeros.
                # Apple resource IDs may be 128 characters; keep composite archive keys below 255.
                request_scope = sha256(request_id.encode()).hexdigest()[:32]
                member_prefix = f"member:{request_scope}:"
                pending = "pending:" + request_scope
                if kind == "ONE_TIME_SNAPSHOT":
                    if has_report and not instances and pending not in records:
                        # 只有在首批生成前观察过清单，才能排除到期删除的旧实例。
                        await save(pending, today, False, {})
                    for key in instances:
                        member = member_prefix + key
                        if member not in records:
                            await save(member, today, False, {})

                async def consume(key, processing):
                    counts = await self._read(app_id, key, processing)
                    if counts is not None:
                        await save(key, processing, False, counts)

                unseen = [(key, processing) for key, processing in instances.items() if key not in records]
                for index in range(0, len(unseen), 4):
                    results = await asyncio.gather(
                        *(consume(*item) for item in unseen[index:index + 4]), return_exceptions=True,
                    )
                    for result in results:
                        if isinstance(result, BaseException):
                            raise result

                if any(key not in records for key in instances):
                    # Apple 尚未发布 segment。不得把这个响应记作零或提交为完整历史。
                    if kind == "ONGOING":
                        return None
                    continue
                if not instances:
                    continue
                if kind == "ONGOING":
                    if request["attributes"].get("stoppedDueToInactivity") is not False:
                        continue
                    prefix = f"window:{request_id}:"
                    anchors = [min(counts) for k, (_, _, counts) in records.items() if k.startswith(prefix)]
                    first = max(today - 34 * _DAY, min([*anchors, *instances.values()]))
                    processing = max(instances.values())
                    marker = prefix + processing.isoformat()
                    if first <= processing - _FINAL and marker not in records:
                        # Only the live retained window after this request started is fully enumerable.
                        await save(marker, processing, False, {first: 0})
                    continue

                members = {k.removeprefix(member_prefix): seen for k, (seen, _, _) in records.items()
                           if k.startswith(member_prefix)}
                marker = _snapshot_key(request_scope, members)
                if marker in records or not members.keys() <= records.keys():
                    continue
                # Apple has no ready flag and generation may take 1–2 days. Explicit event-day evidence is
                # usable at once. A sparse absence needs the same fully read manifest beyond that window.
                pending_since = records[pending][0] if pending in records else None
                if (pending_since is not None and today - pending_since < 35 * _DAY
                        and min(records[k][0] for k in members) >= pending_since
                        and today - max(members.values()) > _FINAL):
                    await save(marker, max(records[k][0] for k in members), True, {})
            return _total(records, start, end)
