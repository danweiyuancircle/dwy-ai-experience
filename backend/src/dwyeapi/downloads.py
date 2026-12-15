"""短期下载凭证及实际流量对账。应用注入授权、存储、日志与配额策略。"""

import asyncio
import logging
from collections.abc import Iterable
from dataclasses import dataclass, field
from datetime import UTC, date, datetime, timedelta
from itertools import islice
from typing import Protocol
from uuid import uuid4

from sqlalchemy import JSON, BigInteger, DateTime, ForeignKey, String, select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker
from sqlalchemy.orm import Mapped, mapped_column

from . import dt
from .database import Base
from .periodic import run_periodic

_logger = logging.getLogger(__name__)


@dataclass(frozen=True)
class SignedLink:
    """只向申请人返回 url、qid 和失效时间,签名摘要供内部核验。"""

    qid: str
    expires_at: datetime
    url: str = field(repr=False)
    signature_hash: str = field(repr=False)


@dataclass(frozen=True)
class DownloadEvent:
    """可信云日志中单次对象响应的正文字节,不含原始 URL。"""

    bucket: str
    key: str
    qid: str
    signature_hash: str
    request_id: str
    sent: int


@dataclass(frozen=True)
class DownloadConfig:
    """单位为秒。宽限期从签名过期时起算,不限制迟到补扣。"""

    ttl_seconds: int = 300
    reconcile_interval_seconds: int = 300
    settlement_grace_seconds: int = 3600

    def __post_init__(self) -> None:
        """拒绝非正周期和过长签名。"""
        if (
            not 0 < self.ttl_seconds <= 3600
            or self.reconcile_interval_seconds <= 0
            or self.settlement_grace_seconds < 0
        ):
            raise ValueError("无效的签名时长、对账间隔或宽限期")


class Download(Base):
    """一个用户一次签发,仅持久化签名摘要,过期后仍接受迟到流量。"""

    __tablename__ = "object_download"
    qid: Mapped[str] = mapped_column(String(32), primary_key=True)
    user_id: Mapped[int] = mapped_column(index=True)
    bucket: Mapped[str] = mapped_column(String(255))
    object_key: Mapped[str]
    signature_hash: Mapped[str] = mapped_column(String(64))
    channel: Mapped[str] = mapped_column(String(16))
    resource: Mapped[str] = mapped_column(String(32))
    usage_date: Mapped[date]
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), index=True)
    file_size: Mapped[int] = mapped_column(BigInteger)
    hold: Mapped[dict] = mapped_column(JSON)
    released: Mapped[bool] = mapped_column(default=False)
    actual_bytes: Mapped[int] = mapped_column(BigInteger, default=0)
    request_count: Mapped[int] = mapped_column(default=0)


class Receipt(Base):
    """同一桶的云请求仅消费一次,Range 分段与重试分别记录。"""

    __tablename__ = "object_download_receipt"
    bucket: Mapped[str] = mapped_column(String(255), primary_key=True)
    request_id: Mapped[str] = mapped_column(String(255), primary_key=True)
    qid: Mapped[str] = mapped_column(ForeignKey("object_download.qid"), index=True)
    sent: Mapped[int] = mapped_column(BigInteger)


class ProcessedLog(Base):
    """云服务生成的不可变日志,全文件入账后才标记完成。"""

    __tablename__ = "object_download_log"
    bucket: Mapped[str] = mapped_column(String(255), primary_key=True)
    key: Mapped[str] = mapped_column(primary_key=True)


class AuthorizationProvider(Protocol):
    """根据已认证身份与业务资源 ID 返回许可的不可变对象,拒绝时抛异常。"""

    async def authorize(self, user_id: int, resource: str, resource_id: str) -> str:
        """返回授权对象键。"""
        ...


class ObjectSize(Protocol):
    """存储元信息只需暴露文件字节数。"""

    size_bytes: int


class StorageProvider(Protocol):
    """按供应商绑定唯一桶,签名必须覆盖 qid、对象、GET 和失效时间。"""

    @property
    def bucket(self) -> str:
        """唯一存储桶标识。"""
        ...

    def stat(self, key: str) -> ObjectSize:
        """查询对象长度。"""
        ...

    def presign_download(self, key: str, qid: str, ttl_seconds: int) -> SignedLink:
        """生成带签名摘要的 GET 凭证。"""
        ...


class AccessLogProvider(Protocol):
    """只读服务端可信、不可变的日志。读取失败须抛异常,不能返回部分成功。"""

    def list_logs(self) -> Iterable[str]:
        """列出不可变日志键。"""
        ...

    def read_events(self, key: str) -> Iterable[DownloadEvent]:
        """按日志键逐条读取可信下载事件。"""
        ...


class QuotaProvider(Protocol):
    """回调与凭证同事务,不得自行提交。reserve 返回 JSON 可序列化的冻结来源。"""

    async def reserve(self, db: AsyncSession, row: Download) -> dict:
        """冻结足额流量并返回分配凭证。"""
        ...

    async def settle(self, db: AsyncSession, row: Download, amount: int) -> None:
        """结算首批流量并释放冻结。"""
        ...

    async def charge_extra(self, db: AsyncSession, row: Download, amount: int) -> None:
        """补扣新到达的一笔请求。"""
        ...

    async def release(self, db: AsyncSession, row: Download) -> None:
        """释放未使用的冻结。"""
        ...


class DownloadRepository(Protocol):
    """持久化边界,配额回调必须与请求去重或冻结在同一原子操作内完成。"""

    async def create(self, row: Download, quota: QuotaProvider) -> None:
        """原子冻结并存储下载记录。"""
        ...

    async def get(self, user_id: int, qid: str) -> Download | None:
        """按用户和下载编号查询。"""
        ...

    async def processed(self, bucket: str) -> set[str]:
        """检查日志是否完成。"""
        ...

    async def complete(self, bucket: str, key: str) -> None:
        """标记日志完成。"""
        ...

    async def record(self, event: DownloadEvent, quota: QuotaProvider) -> None:
        """幂等记录并扣费。"""
        ...

    async def expire(self, bucket: str, cutoff: datetime, quota: QuotaProvider) -> None:
        """处理已过宽限期的冻结。"""
        ...


class SQLAlchemyDownloadRepository:
    """每笔请求独立事务,锁定下载行,进程中断后可从日志开头重放。"""

    def __init__(self, sessions: async_sessionmaker[AsyncSession]):
        self.sessions = sessions

    async def create(self, row: Download, quota: QuotaProvider) -> None:
        """冻结成功后与签发记录一起提交。"""
        async with self.sessions.begin() as db:
            row.hold = await quota.reserve(db, row)
            db.add(row)

    async def get(self, user_id: int, qid: str) -> Download | None:
        """查询时限定凭证归属。"""
        async with self.sessions() as db:
            return await db.scalar(select(Download).filter_by(qid=qid, user_id=user_id))

    async def processed(self, bucket: str) -> set[str]:
        """查询不可变日志的处理进度。"""
        async with self.sessions() as db:
            return set(await db.scalars(select(ProcessedLog.key).where(ProcessedLog.bucket == bucket)))

    async def complete(self, bucket: str, key: str) -> None:
        """整份日志处理完毕后才记录完成。"""
        async with self.sessions.begin() as db:
            await db.merge(ProcessedLog(bucket=bucket, key=key))

    async def record(self, event: DownloadEvent, quota: QuotaProvider) -> None:
        """同一下载可有多个 GET,单次云请求只能入账一次。"""
        async with self.sessions.begin() as db:
            row = await db.get(Download, event.qid, with_for_update=True)
            if not row or (row.bucket, row.object_key, row.signature_hash) != (
                event.bucket,
                event.key,
                event.signature_hash,
            ):
                return
            if await db.get(Receipt, (event.bucket, event.request_id)):
                return
            db.add(Receipt(bucket=event.bucket, request_id=event.request_id, qid=row.qid, sent=event.sent))
            row.actual_bytes += event.sent
            row.request_count += 1
            if row.released:
                await quota.charge_extra(db, row, event.sent)
            elif row.actual_bytes >= row.file_size:
                await quota.settle(db, row, row.actual_bytes)
                row.released = True

    async def expire(self, bucket: str, cutoff: datetime, quota: QuotaProvider) -> None:
        """宽限期结束时结算部分下载或释放空单,继续接受后到请求。"""
        async with self.sessions() as db:
            pending = list(
                await db.scalars(
                    select(Download.qid).where(
                        Download.bucket == bucket,
                        Download.released.is_(False),
                        Download.expires_at <= cutoff,
                    )
                )
            )
        for qid in pending:
            async with self.sessions.begin() as db:
                row = await db.get(Download, qid, with_for_update=True)
                if row and not row.released:
                    if row.actual_bytes:
                        await quota.settle(db, row, row.actual_bytes)
                    else:
                        await quota.release(db, row)
                    row.released = True


@dataclass(kw_only=True)
class DownloadManager:
    """一个管理器绑定一个存储来源,宿主负责启动与取消 run()。"""

    storage: StorageProvider
    access_logs: AccessLogProvider
    authorization: AuthorizationProvider
    quota: QuotaProvider
    repository: DownloadRepository
    config: DownloadConfig = DownloadConfig()

    async def issue(self, *, user_id: int, resource: str, resource_id: str, channel: str) -> SignedLink:
        """仅接受认证上下文中的用户 ID,先鉴权再读取元数据,冻结成功后才能返回链接。"""
        key = await self.authorization.authorize(user_id, resource, resource_id)
        size = (await asyncio.to_thread(self.storage.stat, key)).size_bytes
        if size <= 0:
            raise ValueError("空文件不可签发")
        qid = uuid4().hex
        link = self.storage.presign_download(key, qid, self.config.ttl_seconds)
        if link.qid != qid or not link.signature_hash or link.expires_at <= datetime.now(UTC):
            raise ValueError("无效下载凭证")
        row = Download(
            qid=qid,
            user_id=user_id,
            bucket=self.storage.bucket,
            object_key=key,
            file_size=size,
            signature_hash=link.signature_hash,
            expires_at=link.expires_at,
            usage_date=dt.today(),
            resource=resource,
            channel=channel,
        )
        await self.repository.create(row, self.quota)
        return link

    async def get_download(self, *, user_id: int, qid: str) -> Download | None:
        """按申请人查询计量结果。"""
        return await self.repository.get(user_id, qid)

    async def reconcile(self) -> None:
        """手动或定时执行一轮,日志异常时不提前释放冻结。"""
        bucket = self.storage.bucket
        keys = await asyncio.to_thread(lambda: list(self.access_logs.list_logs()))
        processed = await self.repository.processed(bucket)
        for key in keys:
            if key in processed:
                continue
            events = iter(await asyncio.to_thread(self.access_logs.read_events, key))
            while batch := await asyncio.to_thread(lambda source=events: list(islice(source, 256))):
                for event in batch:
                    if event.bucket != bucket or not event.request_id or event.sent <= 0:
                        raise ValueError("非法下载事件")
                    await self.repository.record(event, self.quota)
            await self.repository.complete(bucket, key)
        cutoff = datetime.now(UTC) - timedelta(seconds=self.config.settlement_grace_seconds)
        await self.repository.expire(bucket, cutoff, self.quota)

    async def run(self) -> None:
        """顺序执行对账,取消由宿主负责。禁止输出可能携带签名的异常原文。"""

        async def tick() -> None:
            try:
                await self.reconcile()
            except Exception as exc:
                _logger.error("download_reconciliation_failed error=%s", type(exc).__name__)

        await run_periodic(tick, interval_seconds=self.config.reconcile_interval_seconds)
