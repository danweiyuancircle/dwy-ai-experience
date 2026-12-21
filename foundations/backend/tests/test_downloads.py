"""验证注入式下载计量,不访问公网。"""

import asyncio
from datetime import UTC, datetime, timedelta

import pytest
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from dwyeapi.downloads import (
    Download,
    DownloadEvent,
    DownloadManager,
    SignedLink,
    SQLAlchemyDownloadRepository,
)
from dwyeapi.storage import ObjectInfo


def test_signed_path_and_expiry():
    from urllib.parse import parse_qs, urlsplit

    from dwyeapi.storage import S3Config, S3Storage

    config = S3Config(
        endpoint_url="https://example.org",
        region="test",
        bucket="private",
        access_key="test",
        secret_key="test",
        addressing_style="path",
    )
    with S3Storage(config) as storage:
        link = storage.presign_download("a/test file", "a" * 32, 65)
        assert urlsplit(link.url).path == "/private/a/test%20file"
        qs = parse_qs(urlsplit(link.url).query)
        assert qs["X-Amz-Expires"] == ["65"]
        assert qs["qid"] == [link.qid]
        assert len(link.signature_hash) == 64
        assert link.url not in repr(link)
        with pytest.raises(ValueError):
            storage.presign_download("a/../secret", "a" * 32, 65)


class Providers:
    bucket = "private"
    events = ()
    calls = ()

    async def authorize(self, user_id, resource, resource_id):
        if user_id != 7:
            raise PermissionError
        return "data/file"

    def stat(self, key):
        return ObjectInfo(key, 100, None)

    def presign_download(self, key, qid, ttl_seconds):
        return SignedLink(qid, datetime.now(UTC) + timedelta(seconds=ttl_seconds), "https://example.org/test", "x" * 64)

    def list_logs(self):
        return [str(i) for i in range(len(self.events))]

    def read_events(self, key):
        return [self.events[int(key)]]

    async def reserve(self, db, row):
        self.calls += (("hold", row.file_size),)
        return {"source": "test"}

    async def settle(self, db, row, amount):
        assert row.hold == {"source": "test"}
        self.calls += (("settle", amount),)

    async def charge_extra(self, db, row, amount):
        self.calls += (("extra", amount),)

    async def release(self, db, row):
        self.calls += (("release", 0),)


@pytest.fixture
async def setup_downloads():
    engine = create_async_engine("sqlite+aiosqlite://")
    async with engine.begin() as conn:
        await conn.run_sync(Download.metadata.create_all)
    sessions = async_sessionmaker(engine, expire_on_commit=False)
    adapter = Providers()
    manager = DownloadManager(
        storage=adapter,
        access_logs=adapter,
        authorization=adapter,
        quota=adapter,
        repository=SQLAlchemyDownloadRepository(sessions),
    )
    yield manager, adapter, sessions
    await engine.dispose()


async def test_replay_and_late_charge(setup_downloads):
    manager, adapter, _ = setup_downloads
    with pytest.raises(PermissionError):
        await manager.issue(user_id=8, resource="book", resource_id="1", channel="web")
    assert not adapter.calls
    link = await manager.issue(user_id=7, resource="book", resource_id="1", channel="web")
    event = DownloadEvent("private", "data/file", link.qid, "x" * 64, "request1", 100)
    adapter.events = (event, event)
    await manager.reconcile()
    adapter.events += (DownloadEvent("private", "data/file", link.qid, "x" * 64, "request2", 70),)
    await manager.reconcile()
    await manager.reconcile()
    assert adapter.calls == (("hold", 100), ("settle", 100), ("extra", 70))
    assert await manager.get_download(user_id=8, qid=link.qid) is None
    assert (await manager.get_download(user_id=7, qid=link.qid)).actual_bytes == 170


async def test_timeout_and_late_event(setup_downloads):
    manager, adapter, sessions = setup_downloads
    link = await manager.issue(user_id=7, resource="book", resource_id="1", channel="web")
    async with sessions.begin() as db:
        row = await db.get(Download, link.qid)
        row.expires_at = datetime.now(UTC) - timedelta(hours=2)
    await manager.reconcile()
    adapter.events = (DownloadEvent("private", "data/file", link.qid, "x" * 64, "request", 50),)
    await manager.reconcile()
    assert adapter.calls == (("hold", 100), ("release", 0), ("extra", 50))


async def test_periodic_reconciliation(setup_downloads):
    manager, adapter, _ = setup_downloads
    link = await manager.issue(user_id=7, resource="book", resource_id="1", channel="web")
    adapter.events = (DownloadEvent("private", "data/file", link.qid, "x" * 64, "segment", 40),)
    assert manager.config.reconcile_interval_seconds == 300
    await manager.reconcile()
    assert adapter.calls == (("hold", 100),)
    adapter.events += (DownloadEvent("private", "data/file", link.qid, "x" * 64, "segment2", 60),)
    task = asyncio.create_task(manager.run())
    try:
        async with asyncio.timeout(3):
            while not (await manager.get_download(user_id=7, qid=link.qid)).released:
                await asyncio.sleep(0.02)
        assert adapter.calls == (("hold", 100), ("settle", 100))
    finally:
        task.cancel()
        with pytest.raises(asyncio.CancelledError):
            await task
