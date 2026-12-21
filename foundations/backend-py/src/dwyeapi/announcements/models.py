"""公告模块 ORM 模型。"""

import uuid as uuid_lib
from datetime import datetime

from sqlalchemy import Boolean, DateTime, String, Text
from sqlalchemy.orm import Mapped, mapped_column

from dwyeapi.database import Base, TimestampMixin


class Announcement(Base, TimestampMixin):
    """公告定义。

    记录各类系统公告(维护通知、警告、普通信息等),按生效时间和过期时间控制展示窗口。
    """

    __tablename__ = "announcements"

    id: Mapped[int] = mapped_column(primary_key=True)
    # uuid 作为对外标识,不暴露自增 id
    uuid: Mapped[str] = mapped_column(
        String(36),
        default=lambda: str(uuid_lib.uuid4()),
        unique=True,
        index=True,
    )
    title: Mapped[str] = mapped_column(String(100))
    content: Mapped[str] = mapped_column(Text)
    # level 枚举:info / warning / maintenance
    level: Mapped[str] = mapped_column(String(16), default="info")
    # published_at:生效时间(含);expired_at:过期时间(不含)
    published_at: Mapped[datetime] = mapped_column(DateTime)
    expired_at: Mapped[datetime] = mapped_column(DateTime)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
