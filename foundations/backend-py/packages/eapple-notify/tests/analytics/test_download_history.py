"""累计首次下载只能使用完整的 Apple Standard 事件日批次。"""

import asyncio
from datetime import UTC, date, datetime, timedelta
from types import SimpleNamespace
from unittest.mock import AsyncMock

import pytest

from dwyeapi.notify.apple.analytics.client import EAppleAnalyticsClient
from dwyeapi.notify.apple.analytics.download_history import EDownloadHistory
from dwyeapi.notify.apple.analytics.models import AnalyticsCollectionError

D = date.fromisoformat


def api():
    return SimpleNamespace(_list=AsyncMock(), _id=EAppleAnalyticsClient._id,
                           _rows=EAppleAnalyticsClient._rows, _download=AsyncMock(),
                           _clock=lambda: datetime(2026, 12, 3, tzinfo=UTC).timestamp())


def item(id_, **attributes):
    return {"id": id_, "attributes": attributes}


def report(*rows):
    return ("Date\tApp Apple Identifier\tDownload Type\tCounts\tTerritory\tSource Type\n" +
            "".join(f"{day}\t123\t{kind}\t{count}\tUS\tSearch\n" for day, kind, count in rows)).encode()


class Archive:
    def __init__(self):
        self.data = {}
        self.acquisition = {}

    async def load_download_history(self, issuer, app):
        return dict(self.acquisition if app.endswith("/acquisition") else self.data)

    async def save_download_instance(self, issuer, app, key, processed, snapshot, counts):
        records = self.acquisition if app.endswith("/acquisition") else self.data
        records.setdefault(key, (processed, snapshot, counts))


def configure(client, requests, instances, segments):
    async def listing(path, resource, query=""):
        if resource == "analyticsReportRequests":
            return [item(key, accessType=kind, stoppedDueToInactivity=False) for key, kind in requests]
        key = path.split("/")[-2]
        if resource == "analyticsReports":
            return [item(key, name="App Downloads Standard"), item("ignored", name="App Downloads Detailed")]
        if resource == "analyticsReportInstances":
            assert query == "&filter[granularity]=DAILY" and key != "ignored"
            return [item(ident, processingDate=day, granularity="DAILY") for ident, day in instances[key]]
        return [item(url, url=url) for url in segments[key]]

    client._list.side_effect = listing


async def pending(reader, client, observed="2026-11-29"):
    clock = client._clock
    client._clock = lambda: datetime.fromisoformat(observed).replace(tzinfo=UTC).timestamp()
    configure(client, [("s", "ONE_TIME_SNAPSHOT")], {"s": []}, {})
    assert await reader.total("issuer", "123", D("2026-11-01"), D("2026-11-28")) is None
    client._clock = clock


async def test_snapshot_zero_days_all_segments_later_ongoing_correction_and_restart():
    c, store = api(), Archive()
    archive = EDownloadHistory(c)
    archive.store = store
    await pending(archive, c)
    configure(c, [("s", "ONE_TIME_SNAPSHOT"), ("o", "ONGOING")],
              {"s": [("snap", "2026-12-01")], "o": [("latest", "2026-12-03")]},
              {"snap": ["a", "b"], "latest": ["c"]})
    data = {"a": report(("2026-11-27", "First-time download", 5)),
            "b": report(("2026-11-27", "First-time download", 3), ("2026-11-29", "Redownload", 8)),
            "c": report(("2026-11-27", "First-time download", 6), ("2026-12-01", "First-time download", 2))}
    c._download.side_effect = lambda url: data[url]
    # A newly visible sparse snapshot might only be the first published batch.
    assert await archive.total("issuer", "123", D("2026-11-26"), D("2026-11-29")) is None
    c._clock = lambda: datetime(2026, 12, 6, tzinfo=UTC).timestamp()
    # Snapshot establishes 11/28 zero. The newer correction replaces both earlier segments.
    assert await archive.total("issuer", "123", D("2026-11-26"), D("2026-11-29")) == 6
    # No complete evidence for 11/30; 12/01 alone cannot bridge the gap.
    assert await archive.total("issuer", "123", D("2026-11-26"), D("2026-12-01")) is None
    configure(c, [("o", "ONGOING")], {"o": [("next", "2026-12-02")]}, {"next": ["d"]})
    data["d"] = report(("2026-11-30", "Manual update", 4))
    restarted = EDownloadHistory(c)
    restarted.store = store
    assert await restarted.total("issuer", "123", D("2026-11-26"), D("2026-12-01")) == 8
    assert await restarted.total("issuer", "123", D("2026-11-28"), D("2026-11-30")) == 0
    assert c._download.await_count == 4


async def test_unfinished_snapshot_resumes_without_committing_gap_or_duplicate_segments():
    c, store = api(), Archive()
    reader = EDownloadHistory(c)
    reader.store = store
    await pending(reader, c)
    instances = {"s": [("one", "2026-12-01"), ("two", "2026-12-02")]}
    chunks = {"one": ["ok"], "two": []}
    configure(c, [("s", "ONE_TIME_SNAPSHOT")], instances, chunks)
    c._download.return_value = report(("2026-11-29", "First-time download", 3))
    assert await reader.total("issuer", "123", D("2026-11-01"), D("2026-11-30")) is None
    assert "one" in store.data and not any(r[1] for r in store.data.values())
    chunks["two"] = ["tail"]
    c._download.return_value = report(("2026-11-30", "Redownload", 1))
    c._clock = lambda: datetime(2026, 12, 6, tzinfo=UTC).timestamp()
    assert await reader.total("issuer", "123", D("2026-11-01"), D("2026-11-30")) == 3
    assert [call.args[0] for call in c._download.await_args_list] == ["ok", "tail"]


@pytest.mark.parametrize("value", ["unknown event", "wrong app", "download failure"])
async def test_invalid_or_incomplete_batch_never_becomes_zero(value):
    c = api()
    configure(c, [("s", "ONE_TIME_SNAPSHOT")], {"s": [("one", "2026-12-01")]}, {"one": ["a"]})
    if value == "download failure":
        c._download.side_effect = AnalyticsCollectionError("analytics_download_error")
    else:
        raw = report(("2026-11-29", "Future type" if value == "unknown event" else "Redownload", 1))
        c._download.return_value = raw.replace(b"123", b"456") if value == "wrong app" else raw
    with pytest.raises(AnalyticsCollectionError):
        await EDownloadHistory(c).total("issuer", "123", D("2026-11-28"), D("2026-11-29"))


async def test_multi_date_snapshot_does_not_supersede_newer_ongoing_correction():
    c = api()
    reader = EDownloadHistory(c)
    await pending(reader, c)
    configure(c, [("s", "ONE_TIME_SNAPSHOT"), ("o", "ONGOING")],
              {"s": [("early", "2026-12-01"), ("late", "2026-12-05")],
               "o": [("fix", "2026-12-03")]}, {"early": ["a"], "late": ["b"], "fix": ["c"]})
    c._download.side_effect = lambda key: report(
        {"a": ("2026-11-27", "First-time download", 5), "b": ("2026-12-03", "Redownload", 1),
         "c": ("2026-11-27", "First-time download", 6)}[key])
    c._clock = lambda: datetime(2026, 12, 5, tzinfo=UTC).timestamp()
    assert await reader.total("issuer", "123", D("2026-11-27"), D("2026-11-27")) == 6
    c._clock = lambda: datetime(2026, 12, 8, tzinfo=UTC).timestamp()
    assert await reader.total("issuer", "123", D("2026-11-26"), D("2026-11-27")) == 6


async def test_thirty_days_of_sparse_ongoing_after_a_snapshot_remain_complete():
    c, store = api(), Archive()
    reader = EDownloadHistory(c)
    reader.store = store
    anchor = D("2026-11-01")
    records = {"s": [("base", "2026-11-03")], "o": [("initial", "2026-11-03")]}
    chunks = {"base": ["base"], "initial": ["initial"]}
    files = {"base": report(("2026-11-01", "First-time download", 5)),
             "initial": report(("2026-11-02", "First-time download", 2))}
    c._download.side_effect = lambda key: files[key]
    configure(c, [("s", "ONE_TIME_SNAPSHOT"), ("o", "ONGOING")], records, chunks)
    for n in range(31):
        stamp = anchor + timedelta(days=n + 2)
        if n:
            key = str(n)
            records["o"].append((key, stamp.isoformat()))
            chunks[key] = [key]
            files[key] = report(((stamp - timedelta(days=1)).isoformat(), "Manual update", 1))
        c._clock = lambda day=stamp: datetime.combine(day, datetime.min.time(), UTC).timestamp()
        assert await reader.total("issuer", "123", anchor, anchor + timedelta(days=n)) == (5 if n == 0 else 7)
    # The first (D+1) value survives a full sweep with no replacement, including across process restarts.
    configure(c, [], {}, {})
    restarted = EDownloadHistory(c)
    restarted.store = store
    assert await restarted.total("issuer", "123", anchor, D("2026-12-01")) == 7


async def test_new_request_one_day_preliminary_does_not_establish_earlier_unobserved_dates():
    c = api()
    configure(c, [("o", "ONGOING")], {"o": [("only", "2026-12-03")]}, {"only": ["a"]})
    c._download.return_value = report(("2026-12-02", "Redownload", 1))
    reader = EDownloadHistory(c)
    assert await reader.total("issuer", "123", D("2026-12-01"), D("2026-12-01")) == 0
    assert await reader.total("issuer", "123", D("2026-11-30"), D("2026-12-01")) is None


async def test_expired_unread_snapshot_member_never_becomes_a_zero_history():
    c = api()
    records = {"s": [("early", "2026-11-20"), ("late", "2026-12-01")]}
    chunks = {"early": [], "late": ["data"]}
    configure(c, [("s", "ONE_TIME_SNAPSHOT")], records, chunks)
    c._download.return_value = report(("2026-11-29", "First-time download", 2))
    reader = EDownloadHistory(c)
    assert await reader.total("issuer", "123", D("2026-11-01"), D("2026-11-29")) is None
    records["s"].pop(0)
    c._clock = lambda: datetime(2026, 12, 10, tzinfo=UTC).timestamp()
    assert await reader.total("issuer", "123", D("2026-11-01"), D("2026-11-29")) is None


async def test_late_snapshot_member_invalidates_old_coverage_even_if_its_segment_is_pending():
    c, store = api(), Archive()
    reader = EDownloadHistory(c)
    reader.store = store
    await pending(reader, c)
    records = {"s": [("first", "2026-12-02")]}
    chunks = {"first": ["a"]}
    configure(c, [("s", "ONE_TIME_SNAPSHOT")], records, chunks)
    files = {"a": report(("2026-11-29", "First-time download", 3)),
             "b": report(("2026-11-27", "First-time download", 8))}
    c._download.side_effect = lambda url: files[url]
    start, end = D("2026-11-26"), D("2026-11-29")
    assert await reader.total("issuer", "123", start, end) is None
    c._clock = lambda: datetime(2026, 12, 6, tzinfo=UTC).timestamp()
    assert await reader.total("issuer", "123", start, end) == 3
    records["s"].append(("second", "2026-12-02"))
    chunks["second"] = []
    assert await reader.total("issuer", "123", start, end) is None
    # First member disappeared but its successfully archived counts remain part of the full manifest.
    records["s"].pop(0)
    chunks["second"] = ["b"]
    c._clock = lambda: datetime(2026, 12, 9, tzinfo=UTC).timestamp()
    assert await reader.total("issuer", "123", start, end) == 11


async def test_ongoing_sweep_after_retention_gap_does_not_invent_missing_days():
    c = api()
    reader = EDownloadHistory(c)
    c._clock = lambda: datetime(2026, 10, 3, tzinfo=UTC).timestamp()
    instances = {"o": [("first", "2026-10-01"), ("early", "2026-10-03")]}
    chunks = {"first": ["a"], "early": ["b"], "late": ["c"]}
    files = {"a": report(("2026-09-30", "Redownload", 1)),
             "b": report(("2026-10-01", "First-time download", 3)),
             "c": report(("2026-12-01", "First-time download", 2))}
    c._download.side_effect = lambda url: files[url]
    configure(c, [("o", "ONGOING")], instances, chunks)
    assert await reader.total("issuer", "123", D("2026-10-01"), D("2026-10-01")) == 3
    c._clock = lambda: datetime(2026, 12, 3, tzinfo=UTC).timestamp()
    instances["o"] = [("late", "2026-12-03")]
    assert await reader.total("issuer", "123", D("2026-10-01"), D("2026-12-01")) is None


async def test_first_observation_of_truncated_old_snapshot_cannot_prove_historical_zeros():
    c = api()
    reader = EDownloadHistory(c)
    configure(c, [("s", "ONE_TIME_SNAPSHOT")], {"s": [("last", "2026-12-05")]}, {"last": ["a"]})
    c._download.return_value = report(("2026-12-03", "First-time download", 3))
    for day in ("2027-01-05", "2027-01-08"):
        c._clock = lambda day=day: datetime.fromisoformat(day).replace(tzinfo=UTC).timestamp()
        assert await reader.total("issuer", "123", D("2026-11-25"), D("2026-12-03")) is None
        assert await reader.total("issuer", "123", D("2026-12-03"), D("2026-12-03")) == 3


def acquisition_reports(c, instances, files):
    async def listing(path, resource, query=""):
        key = path.split("/")[-2]
        if resource == "analyticsReportRequests":
            return [item("s", accessType="ONE_TIME_SNAPSHOT", stoppedDueToInactivity=False)]
        if resource == "analyticsReports":
            return [item("d", name="App Downloads Standard"),
                    item("e", name="App Store Discovery and Engagement Standard")]
        if resource == "analyticsReportInstances":
            assert query == "&filter[granularity]=DAILY"
            return [item(identity, granularity="DAILY", processingDate=p) for identity, p in instances[key]]
        return [item(key, url=key)]
    c._list.side_effect = listing
    c._download.side_effect = lambda key: files[key]


def engagement(*rows):
    return ("Date\tApp Apple Identifier\tEvent\tPage Type\tCounts\tUnique Counts\n" +
            "".join(f"{day}\t123\t{event}\t{page}\t{count}\t999\n"
                    for day, event, page, count in rows)).encode()


async def test_acquisition_shares_two_files_and_replaces_all_metrics_by_event_day():
    c, store = api(), Archive()
    reader = EDownloadHistory(c)
    reader.store = store
    day = D("2026-11-30")
    reports = {"d": [("d1", "2026-12-02")], "e": [("e1", "2026-12-03")]}
    files = {"d1": report(("2026-11-30", "First-time download", 7), ("2026-11-30", "First-time download", -1),
                          ("2026-11-30", "Redownload", 4), ("2026-11-30", "Redownload", -2)),
             "e1": engagement(("2026-11-30", "Impression", "Store", 20),
                              ("2026-11-30", "Page view", "Product page", 5),
                              ("2026-11-30", "Page view", "Editorial page", 13))}
    acquisition_reports(c, reports, files)
    assert await reader.as_of("issuer", "123", day, day) == {
        "first_downloads": (day, 6), "redownloads": (day, 2),
        "impressions": (day, 20), "page_views": (day, 5)}
    assert c._download.await_count == 2
    assert all("|" not in key for key in store.data)
    assert "redownloads|d1" in store.acquisition
    assert sum(call.args[1] == "analyticsReports" for call in c._list.await_args_list) == 1
    reports["e"].append(("fix", "2026-12-04"))
    c._clock = lambda: datetime(2026, 12, 6, tzinfo=UTC).timestamp()
    files["fix"] = engagement(("2026-11-30", "Impression", "Store", 15))
    after = EDownloadHistory(c)
    after.store = store
    assert await after.as_of("issuer", "123", day, day) == {
        "first_downloads": (day, 6), "redownloads": (day, 2),
        "impressions": (day, 15), "page_views": (day, 0)}
    assert c._download.await_count == 3


async def test_old_download_archive_is_not_evidence_for_other_counts():
    from hashlib import sha256

    c, store = api(), Archive()
    scope = sha256(b"s").hexdigest()[:32]
    store.data = {"d1": (D("2026-12-02"), False, {D("2026-11-30"): 9}),
                  "pending:" + scope: (D("2026-11-26"), False, {}),
                  "member:" + scope + ":d1": (D("2026-11-27"), False, {})}
    reader = EDownloadHistory(c)
    reader.store = store
    files = {"d1": report(("2026-11-30", "First-time download", 9), ("2026-11-30", "Redownload", 2))}
    reports = {"d": [], "e": [("e1", "2026-12-03")]}
    files["e1"] = engagement(("2026-11-30", "Impression", "Store", 11))
    acquisition_reports(c, reports, files)
    end = D("2026-11-30")
    assert await reader.as_of("issuer", "123", end, end) == {
        "first_downloads": (end, 9), "impressions": (end, 11), "page_views": (end, 0)}
    reports["d"].append(("d1", "2026-12-02"))
    assert await reader.as_of("issuer", "123", D("2026-11-29"), end) == {
        "first_downloads": (end, 9), "redownloads": (end, 2)}
    assert c._download.await_count == 2


async def test_end_date_differs_between_download_and_discovery_and_stops_at_first_gap():
    c = api()
    reader = EDownloadHistory(c)
    first, end = D("2026-11-29"), D("2026-11-30")
    reports = {"d": [("d1", "2026-12-02")], "e": [("e1", "2026-12-02")]}
    files = {"d1": report(("2026-11-29", "Redownload", 1), ("2026-11-30", "First-time download", 2)),
             "e1": engagement(("2026-11-29", "Impression", "Store", 3),
                              ("2026-11-30", "Page view", "Product page", 20))}
    acquisition_reports(c, reports, files)
    assert await reader.as_of("issuer", "123", first, end) == {
        "first_downloads": (end, 2), "redownloads": (end, 1),
        "impressions": (first, 3), "page_views": (first, 0)}
    assert await reader.as_of("issuer", "123", first - timedelta(days=1), end) == {}


@pytest.mark.parametrize("failure", ["malformed", "deadline"])
async def test_slow_or_invalid_downloads_keep_independent_discovery(failure):
    c = api()
    reader = EDownloadHistory(c)
    day = D("2026-11-30")
    reports = {"d": [(f"d{i}", "2026-12-03") for i in range(4)], "e": [("e1", "2026-12-03")]}
    acquisition_reports(c, reports, {})

    async def fetch(key):
        if key == "e1":
            return engagement(("2026-11-30", "Impression", "Store", 7))
        if failure == "deadline":
            await asyncio.Event().wait()
        return b"bad-header"

    c._download.side_effect = fetch
    limit = asyncio.get_running_loop().time() + 0.1 if failure == "deadline" else None
    assert await reader.as_of("issuer", "123", day, day, deadline=limit) == {
        "impressions": (day, 7), "page_views": (day, 0)}


async def test_discovery_pending_separate_from_old_download_members_after_restart():
    from hashlib import sha256

    c, store = api(), Archive()
    reader = EDownloadHistory(c)
    reader.store = store
    scope = sha256(b"s").hexdigest()[:32]
    old = D("2026-11-24")
    store.data = {"pending:" + scope: (old, False, {}),
                  "member:" + scope + ":expired": (old, False, {}),
                  "expired": (D("2026-11-27"), False, {old: 5})}
    now = datetime(2026, 11, 27, tzinfo=UTC)
    c._clock = lambda: now.timestamp()
    reports = {"d": [], "e": []}
    files = {}
    acquisition_reports(c, reports, files)
    end = D("2026-11-30")
    assert await reader.as_of("issuer", "123", old, end) == {"first_downloads": (old, 5)}
    assert store.acquisition == {"discovery|pending:" + scope: (now.date(), False, {})}
    now = datetime(2026, 12, 4, tzinfo=UTC)
    for source in reports:
        reports[source].append((source, "2026-12-04"))
    files.update(d=report(("2026-12-01", "Redownload", 1)), e=engagement(("2026-12-01", "Tap", "Store", 3)))
    await reader.as_of("issuer", "123", old, end)
    now += timedelta(days=3)
    reader = EDownloadHistory(c)
    reader.store = store
    assert await reader.as_of("issuer", "123", old, end) == {
        "first_downloads": (end, 5), "impressions": (end, 0), "page_views": (end, 0)}
    assert (await reader.total("issuer", "123", old, end)) == 5
