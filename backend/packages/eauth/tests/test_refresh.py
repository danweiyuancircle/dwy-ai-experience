"""宿主表和策略隔离。"""

from datetime import datetime, timedelta
from hashlib import sha256
from secrets import token_urlsafe

import pytest
from sqlalchemy import DateTime, String, select
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column

from dwyeapi.auth import AuthError, PasswordPolicy
from dwyeapi.auth.passwords import hash_password
from dwyeapi.auth.refresh import ERefreshSessions, RefreshPolicy


class Base(DeclarativeBase):
    pass


class Account(Base):
    __tablename__ = "accounts"
    id: Mapped[int] = mapped_column(primary_key=True)
    active: Mapped[bool] = mapped_column(default=True)


class Session(Base):
    __tablename__ = "login_history"
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int]
    family_id: Mapped[str]
    token_hash: Mapped[str] = mapped_column(String(64), unique=True)
    client: Mapped[str]
    created_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.now)
    expires_at: Mapped[datetime]
    revoked_at: Mapped[datetime | None]
    replaced_by_id: Mapped[int | None]
    ip: Mapped[str | None]
    user_agent: Mapped[str | None]


@pytest.fixture
async def db():
    engine = create_async_engine("sqlite+aiosqlite://")
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    async with async_sessionmaker(engine, expire_on_commit=False)() as session:
        session.add_all([Account(id=1), Account(id=2)])
        await session.commit()
        yield session
    await engine.dispose()


def sessions(db, now, cap=2):
    return ERefreshSessions(
        db,
        model=Session,
        policy=RefreshPolicy(refresh_idle_days=1, max_refresh_sessions=cap),
        active_user=lambda uid: select(Account).where(Account.id == uid, Account.active.is_(True)),
        clock=lambda: now,
    )


REQUEST = dict(client="browser", ip=None, user_agent=None)


async def test_existing_digest_rotation_and_replay(db):
    now = datetime.now()
    old = token_urlsafe(32)
    row = Session(
        user_id=1,
        family_id="first",
        client="browser",
        expires_at=now + timedelta(hours=1),
        token_hash=sha256(old.encode()).hexdigest(),
    )
    db.add(row)
    await db.commit()
    store = sessions(db, now)
    independent = await store.issue(1, **REQUEST)
    fresh, owner = await store.rotate(old, **REQUEST)
    assert owner.id == 1
    successor = await db.get(Session, row.replaced_by_id)
    assert successor.expires_at == now + timedelta(days=1)
    assert successor.token_hash == sha256(fresh.encode()).hexdigest()
    for value in (old, fresh):
        with pytest.raises(AuthError, match="会话"):
            await store.rotate(value, **REQUEST)
    await store.revoke_raw(independent)
    with pytest.raises(AuthError):
        await store.rotate(independent, **REQUEST)


async def test_cap_and_account_isolation(db):
    now = datetime.now()
    store = sessions(db, now, cap=1)
    first = await store.issue(1, **REQUEST)
    other = await store.issue(2, **REQUEST)
    current = await store.issue(1, **REQUEST)
    with pytest.raises(AuthError):
        await store.rotate(first, **REQUEST)
    await store.revoke_all_for_user(1)
    with pytest.raises(AuthError):
        await store.rotate(current, **REQUEST)
    new, owner = await store.rotate(other, **REQUEST)
    assert owner.id == 2
    owner.active = False
    await db.commit()
    with pytest.raises(AuthError):
        await store.rotate(new, **REQUEST)


async def test_expiry(db):
    now = datetime.now()
    raw = await sessions(db, now).issue(1, **REQUEST)
    with pytest.raises(AuthError):
        await sessions(db, now + timedelta(days=1)).rotate(raw, **REQUEST)


def test_existing_password_respects_bcrypt_boundary():
    policy = PasswordPolicy(min_length=15)
    old = token_urlsafe(6)
    stored = hash_password(old)
    assert policy.matches_existing(old, stored)
    assert not policy.matches_existing("界" * 25, stored)
    assert not policy.matches_existing("", stored)
