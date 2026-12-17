"""宿主迁移的账号隔离快照、调度租约和持久 outbox。"""

import hashlib
import re
import time
from dataclasses import dataclass
from datetime import date, timedelta
from uuid import uuid4

from dwyeapi.notify.sqlalchemy import build_delivery_table
from sqlalchemy import (
    JSON,
    BigInteger,
    Boolean,
    Column,
    Date,
    MetaData,
    String,
    Table,
    delete,
    select,
    update,
)
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.dialects.sqlite import insert as sqlite_insert

from ..appearance import app_appearance
from .appearance import COLLECTION_FAILED_APPEARANCE, REPORT_APPEARANCES
from .models import AppleBusinessSnapshot

REVENUE_SCOPE = "revenue"
BUSINESS_SCOPE = "business"
WEEKLY_SCOPE = "business-weekly"
_REVENUE_PERIODS = {
    "revenue_weekly": lambda start, end: start.weekday() == 0 and (end - start).days == 6,
    "revenue_monthly": lambda start, end: (
        start.day == 1 and start <= end and end.month == start.month and end.year == start.year
        and (end + timedelta(days=1)).day == 1
    ),
}


@dataclass(frozen=True, slots=True)
class AnalyticsTables:
    """表共用宿主数据库。手动装配旧表时可省略下载历史。"""

    state: Table
    snapshots: Table
    deliveries: Table
    download_history: Table | None = None


@dataclass(frozen=True, slots=True)
class AppReport:
    """调度租约内提交的单应用报表和有序投递分段。"""

    app_id: str
    name: str
    period: str
    start: date
    end: date
    parts: list[str]


def build_analytics_tables(metadata: MetaData, prefix: str = "app_store_analytics") -> AnalyticsTables:
    """返回 Alembic 使用的定义；issuer_id 隔离同 App 的不同 Apple 账号。"""
    if not isinstance(prefix, str) or re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]{0,50}", prefix) is None:
        raise ValueError("Invalid analytics table prefix")
    state = Table(
        prefix + "_state",
        metadata,
        Column("issuer_id", String(128), primary_key=True),
        Column("app_id", String(128), primary_key=True),
        Column("last_report_date", Date),
        Column("last_success_at", BigInteger),
        Column("next_poll_at", BigInteger, nullable=False, server_default="0"),
        Column("lease_until", BigInteger, nullable=False, server_default="0"),
        Column("lease_token", String(36)),
    )
    snapshots = Table(
        prefix + "_snapshots",
        metadata,
        Column("issuer_id", String(128), primary_key=True),
        Column("app_id", String(128), primary_key=True),
        Column("report_date", Date, primary_key=True),
        Column("collected_at", BigInteger, nullable=False, index=True),
        Column("payload", JSON, nullable=False),
    )
    deliveries = build_delivery_table(metadata, prefix + "_deliveries", scope_length=255)
    deliveries.append_column(Column("created_at", BigInteger, nullable=False, index=True))
    history = Table(
        prefix + "_download_history",
        metadata,
        Column("issuer_id", String(128), primary_key=True),
        Column("app_id", String(128), primary_key=True),
        Column("instance_id", String(255), primary_key=True),
        Column("processing_date", Date, nullable=False),
        Column("is_snapshot", Boolean, nullable=False),
        Column("counts", JSON, nullable=False),
    )
    return AnalyticsTables(state, snapshots, deliveries, history)


def _scope(issuer_id, app_id):
    if any(not isinstance(v, str) or not 1 <= len(v) <= 128 or ":" in v for v in (issuer_id, app_id)):
        raise ValueError("Invalid analytics account or application scope")
    scope = issuer_id + ":" + app_id
    if len(scope) > 255:
        raise ValueError("Invalid analytics delivery scope")
    return scope


def _insert(db, table):
    factory = {"sqlite": sqlite_insert, "postgresql": pg_insert}.get(db.get_bind().dialect.name)
    if factory is None:
        raise ValueError("Analytics store requires PostgreSQL or SQLite")
    return factory(table)


def _delivery_id(scope, period, start, end, index):
    identity = f"{scope}:{period}:{start.isoformat()}:{end.isoformat()}"
    # 公共队列按 id 排序；分段编号放在哈希后，保持首次投递顺序。
    return f"{end.isoformat()}:{period}:{hashlib.sha256(identity.encode()).hexdigest()[:32]}:{index:04}"


class EAnalyticsStore:
    """网络采集在事务外；提交必须仍持有效租约，快照和通知原子落库。"""

    def __init__(self, sessions, tables: AnalyticsTables, *, clock=time.time):
        """注入宿主会话、表和可控时钟，不持有引擎生命周期。"""
        self.sessions, self.tables, self.clock = sessions, tables, clock

    async def claim(
        self, issuer_id: str, app_id: str, report_date: date, *, lease_seconds: int = 300
    ) -> str | None:
        """仅领取未完成日期；租约过期后另一 worker 可接管，重启不重复采集。"""
        _scope(issuer_id, app_id)
        if type(report_date) is not date or type(lease_seconds) is not int or not 1 <= lease_seconds <= 3600:
            raise ValueError("Invalid analytics schedule")
        table, now, token = self.tables.state, int(self.clock()), str(uuid4())
        async with self.sessions.begin() as db:
            await db.execute(
                _insert(db, table)
                .values(issuer_id=issuer_id, app_id=app_id)
                .on_conflict_do_nothing(index_elements=["issuer_id", "app_id"])
            )
            result = await db.execute(
                update(table)
                .where(
                    table.c.issuer_id == issuer_id,
                    table.c.app_id == app_id,
                    table.c.lease_until <= now,
                    table.c.next_poll_at <= now,
                    table.c.last_report_date.is_(None) | (table.c.last_report_date < report_date),
                )
                .values(lease_token=token, lease_until=now + lease_seconds)
            )
            return token if result.rowcount else None

    async def load_download_history(
        self, issuer_id: str, app_id: str,
    ) -> dict[str, tuple[date, bool, dict[date, int]]]:
        """读取该账号与应用已归档的 Apple 实例和完整覆盖标记。"""
        table = self.tables.download_history
        async with self.sessions() as db:
            rows = await db.execute(
                select(table).where(table.c.issuer_id == issuer_id, table.c.app_id == app_id)
            )
            return {
                row.instance_id: (row.processing_date, row.is_snapshot, {
                    date.fromisoformat(day): count for day, count in row.counts.items()
                })
                for row in rows
            }

    async def save_download_instance(
        self, issuer_id: str, app_id: str, instance_id: str, processing_date: date,
        is_snapshot: bool, counts: dict[date, int],
    ) -> None:
        """同一不可变 Apple 实例只存一次，所有分段核验完成后才可调用。"""
        table = self.tables.download_history
        async with self.sessions.begin() as db:
            await db.execute(_insert(db, table).values(
                issuer_id=issuer_id, app_id=app_id, instance_id=instance_id,
                processing_date=processing_date, is_snapshot=is_snapshot,
                counts={day.isoformat(): count for day, count in counts.items()},
            ).on_conflict_do_nothing(index_elements=["issuer_id", "app_id", "instance_id"]))

    async def load(self, issuer_id: str, app_id: str, start: date, end: date) -> list[AppleBusinessSnapshot]:
        """读取包含边界的归一化日期区间，不把缺日补成零。"""
        _scope(issuer_id, app_id)
        table = self.tables.snapshots
        async with self.sessions() as db:
            payloads = (
                (
                    await db.execute(
                        select(table.c.payload)
                        .where(
                            table.c.issuer_id == issuer_id,
                            table.c.app_id == app_id,
                            table.c.report_date >= start,
                            table.c.report_date <= end,
                        )
                        .order_by(table.c.report_date)
                    )
                )
                .scalars()
                .all()
            )
        return [AppleBusinessSnapshot.model_validate(payload) for payload in payloads]

    async def revenue_queued(self, issuer_id: str, period: str, start: date, end: date) -> bool:
        """检查是否已有该周期的收入报表入队；按应用重查应使用 queued_apps。"""
        scope = _scope(issuer_id, REVENUE_SCOPE)
        outbox = self.tables.deliveries
        period_key = "revenue_" + period
        if period_key not in _REVENUE_PERIODS or not _REVENUE_PERIODS[period_key](start, end):
            return False
        async with self.sessions() as db:
            return await db.scalar(
                select(outbox.c.id).where(
                    outbox.c.app_id == scope,
                    outbox.c.id.startswith(f"{end.isoformat()}:{period_key}:", autoescape=True),
                ).limit(1)
            ) is not None

    async def queued_apps(
        self, issuer_id: str, schedule: str, apps, period: str, start: date, end: date, *, selected=None,
    ) -> set[str]:
        """识别单应用首段及升级前的合并记录，防止同周期重复推送。"""
        schedule_scope = _scope(issuer_id, schedule)
        grouped_id = _delivery_id(schedule_scope, period, start, end, 0)
        scopes = {_scope(issuer_id, app_id): app_id for app_id in apps}
        ids = {_delivery_id(scope, period, start, end, 0): app_id for scope, app_id in scopes.items()}
        outbox = self.tables.deliveries
        async with self.sessions() as db:
            found = await db.execute(
                select(outbox.c.id, outbox.c.app_id, outbox.c.status, outbox.c.payload).where(
                    outbox.c.app_id.in_([schedule_scope, *scopes]),
                    outbox.c.id.in_([grouped_id, *ids]),
                )
            )
            covered = set()
            for delivery_id, scope, status, payload in found:
                if delivery_id == grouped_id:
                    if status == "suppressed":
                        continue
                    members = payload.get("app_ids")
                    if members is None:
                        return set(apps)
                    # 旧未完成合报如包含已撤销的应用，发送队列会抑制全部正文。
                    finished = status not in ("pending", "retry", "processing")
                    delivered = any(
                        target["status"] == "sent" for target in payload.get("notifications", {}).values()
                    )
                    if finished or delivered or selected is None or set(members) <= selected:
                        covered.update(set(members).intersection(apps))
                    continue
                if scope == schedule_scope or status != "suppressed":
                    covered.add(ids[delivery_id])
            return covered

    async def complete(
        self,
        issuer_id: str,
        app_id: str,
        token: str,
        snapshots: list[AppleBusinessSnapshot],
        *,
        report_date: date,
        messages: list,
        next_poll_at: int,
        app_ids: dict[str, list[str]] | None = None,
        targets: dict[str, str] | None = None,
        pending_apps: bool = False,
    ) -> bool:
        """替换日期版本并按账号/App/期间/分段去重；失效 worker 不得写入任何内容。"""
        scope = _scope(issuer_id, app_id)
        if app_id == REVENUE_SCOPE:
            if snapshots:
                raise ValueError("Revenue collection does not write daily snapshots")
            periods = _REVENUE_PERIODS
        elif app_id in (BUSINESS_SCOPE, WEEKLY_SCOPE):
            if snapshots:
                raise ValueError("Aggregated reports do not write app snapshots")
            periods = {
                "daily": lambda start, end: start == end,
                "ratings_weekly": lambda start, end: (end - start).days == 6,
                "weekly": lambda start, end: (end - start).days == 6,
            }
        elif not 1 <= len(snapshots) <= 7 or any(s.app_id != app_id for s in snapshots):
            raise ValueError("Invalid analytics snapshot batch")
        else:
            periods = {
                "daily": lambda start, end: start == end,
                "weekly": lambda start, end: (end - start).days == 6,
            }
        table, state, outbox = self.tables.snapshots, self.tables.state, self.tables.deliveries
        now = int(self.clock())
        key = (state.c.issuer_id == issuer_id, state.c.app_id == app_id, state.c.lease_token == token)
        async with self.sessions.begin() as db:
            fenced = await db.execute(
                update(state).where(*key, state.c.lease_until > now).values(lease_token=token)
            )
            if not fenced.rowcount:
                return False
            for snapshot in snapshots:
                values = dict(payload=snapshot.model_dump(mode="json"), collected_at=now)
                await db.execute(
                    _insert(db, table)
                    .values(issuer_id=issuer_id, app_id=app_id, report_date=snapshot.report_date, **values)
                    .on_conflict_do_update(index_elements=["issuer_id", "app_id", "report_date"], set_=values)
                )
            for message in messages:
                delivery_scope = scope
                if isinstance(message, AppReport):
                    period, start, end, parts = message.period, message.start, message.end, message.parts
                    delivery_scope = _scope(issuer_id, message.app_id)
                    included = [message.app_id]
                else:
                    period, start, end, parts = message
                    included = app_ids[period] if app_ids is not None else None
                if period not in periods or not periods[period](start, end):
                    raise ValueError("Invalid analytics notification period")
                appearance = REPORT_APPEARANCES[period]
                if isinstance(message, AppReport):
                    appearance = app_appearance(appearance, message.name)
                for index, content in enumerate(parts):
                    if not isinstance(content, str) or not 1 <= len(content.encode("utf-16-le")) // 2 <= 2000:
                        raise ValueError("Invalid analytics notification content")
                    payload = {
                        "content": content,
                        "appearance": appearance.model_dump(exclude_unset=True),
                    }
                    if included is not None:
                        payload["app_ids"] = included
                    if targets is not None:
                        payload["notifications"] = {
                            name: dict(fingerprint=fingerprint, status="pending", attempts=0,
                                       next_attempt_at=0, error_code=None, message_id=None)
                            for name, fingerprint in targets.items()
                        }
                    await db.execute(
                        _insert(db, outbox)
                        .values(
                            app_id=scope,
                            id=_delivery_id(delivery_scope, period, start, end, index),
                            event_type="analytics." + period,
                            payload=payload,
                            status="pending",
                            created_at=now,
                        )
                        .on_conflict_do_nothing(index_elements=["app_id", "id"])
                    )
            # 已就绪的应用先入队，未就绪的应用在同一统计期重查。
            report_state = {} if pending_apps else {"last_report_date": report_date}
            await db.execute(
                update(state)
                .where(*key)
                .values(
                    last_success_at=now,
                    next_poll_at=next_poll_at,
                    lease_token=None,
                    lease_until=0,
                    **report_state,
                )
            )
            return True

    async def fail(
        self,
        issuer_id: str,
        app_id: str,
        token: str,
        report_date: date,
        *,
        app_name: str,
        notification_name: str | None = None,
        retry_seconds: int = 60,
    ) -> bool:
        """同 App/统计日最多一条安全告警；入队与释放租约同事务，不妨碍后续成功日报。"""
        scope = _scope(issuer_id, app_id)
        if type(report_date) is not date or type(retry_seconds) is not int or not 1 <= retry_seconds <= 86400:
            raise ValueError("Invalid analytics failure schedule")
        state, outbox, now = self.tables.state, self.tables.deliveries, int(self.clock())
        async with self.sessions.begin() as db:
            fenced = await db.execute(
                update(state)
                .where(
                    state.c.issuer_id == issuer_id,
                    state.c.app_id == app_id,
                    state.c.lease_token == token,
                    state.c.lease_until > now,
                )
                .values(lease_token=None, lease_until=0, next_poll_at=now + retry_seconds)
            )
            if not fenced.rowcount:
                return False
            name = str(app_name)[:128].replace("@", "＠").replace("\n", " ").replace("\r", " ")
            await db.execute(
                _insert(db, outbox)
                .values(
                    app_id=scope,
                    id=_delivery_id(scope, "failed", report_date, report_date, 0),
                    event_type="analytics.collection_failed",
                    payload={
                        "content": f"**【Apple 经营采集失败】**\n应用：{name}\n"
                        f"统计日：{report_date.isoformat()}\n"
                        "错误码：ANALYTICS_COLLECTION_FAILED\n采集将自动重试；失败不表示经营指标为 0。",
                        "appearance": app_appearance(
                            COLLECTION_FAILED_APPEARANCE, notification_name or app_name,
                        ).model_dump(exclude_unset=True),
                    },
                    status="pending",
                    created_at=now,
                )
                .on_conflict_do_nothing(index_elements=["app_id", "id"])
            )
            return True

    async def release(self, issuer_id: str, app_id: str, token: str, *, retry_seconds: int = 60) -> None:
        """失败仅延迟本租约的下一次尝试，旧 worker 不能解除新租约。"""
        _scope(issuer_id, app_id)
        if type(retry_seconds) is not int or not 1 <= retry_seconds <= 86400:
            raise ValueError("Invalid analytics retry schedule")
        table = self.tables.state
        async with self.sessions.begin() as db:
            await db.execute(
                update(table)
                .where(table.c.issuer_id == issuer_id, table.c.app_id == app_id, table.c.lease_token == token)
                .values(lease_token=None, lease_until=0, next_poll_at=int(self.clock()) + retry_seconds)
            )

    async def cleanup(self, issuer_id: str, retention_days: int) -> int:
        """仅清理当前账号的历史快照和通知正文，不删除去重调度状态。"""
        if type(retention_days) is not int or not 1 <= retention_days <= 3650:
            raise ValueError("Invalid analytics retention")
        _scope(issuer_id, "scope")
        cutoff, deleted = int(self.clock()) - retention_days * 86400, 0
        async with self.sessions.begin() as db:
            snapshots = self.tables.snapshots
            result = await db.execute(
                delete(snapshots).where(snapshots.c.issuer_id == issuer_id, snapshots.c.collected_at < cutoff)
            )
            deleted += result.rowcount
            outbox = self.tables.deliveries
            # 不使用 LIKE：账号输入中的 SQL 通配符不能跨租户清理。
            scopes = select(self.tables.state.c.app_id).where(self.tables.state.c.issuer_id == issuer_id)
            apps = (await db.execute(scopes)).scalars().all()
            if apps:
                result = await db.execute(
                    delete(outbox).where(
                        outbox.c.app_id.in_([_scope(issuer_id, app) for app in apps]),
                        outbox.c.created_at < cutoff,
                    )
                )
                deleted += result.rowcount
        return deleted
