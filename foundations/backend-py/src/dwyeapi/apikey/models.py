"""SDK 密钥独立于宿主登录表。"""

import uuid as uuid_lib
from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import DateTime, Integer, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column

from dwyeapi.database import Base, TimestampMixin


class ApiKeyConfig(BaseModel):
    """一个实例对应一种客户端和独立的 Redis 命名空间。"""

    model_config = ConfigDict(extra="forbid", frozen=True)
    namespace: str = Field(pattern=r"^[A-Za-z0-9._-]+$", max_length=128)
    client: str = Field(default="sdk", pattern=r"^[A-Za-z0-9_-]+$", max_length=16)
    timestamp_drift_seconds: int = Field(default=300, ge=1, le=3600)
    daily_call_limit: int | None = Field(default=None, ge=1)
    usage_update_seconds: int = Field(default=300, ge=0)


class ApiKey(Base, TimestampMixin):
    """宿主负责用户外键与数据访问权限,不得对外序列化本表。"""

    __tablename__ = "api_keys"
    __table_args__ = (UniqueConstraint("user_id", "client", name="uq_api_keys_user_id_client"),)

    id: Mapped[int] = mapped_column(primary_key=True, comment="主键自增 ID")
    uuid: Mapped[str] = mapped_column(
        String(36), default=lambda: str(uuid_lib.uuid4()), unique=True, index=True, comment="对外标识"
    )
    user_id: Mapped[int] = mapped_column(Integer, index=True, comment="所属用户;与 client 联合唯一")
    client: Mapped[str] = mapped_column(
        String(16),
        comment="应用指定的客户端类型",
    )
    access_key: Mapped[str] = mapped_column(
        String(32), unique=True, index=True, comment="AK 公开标识符,32 位,随请求 Header 传输"
    )
    sign_secret: Mapped[str] = mapped_column(String(64), comment="SK HMAC 签名密钥,64 位,服务端明文存储用于验签")
    last_used_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True, comment="最近一次成功验签时间")
    last_used_ip: Mapped[str | None] = mapped_column(
        String(45), nullable=True, comment="最近一次成功验签的来源 IP(IPv6 最大 45 字符)"
    )
    revoked_at: Mapped[datetime | None] = mapped_column(
        DateTime, nullable=True, comment="吊销时间;非空即视为已吊销,鉴权直接拒绝"
    )
    revoke_reason: Mapped[str | None] = mapped_column(String(200), nullable=True, comment="吊销原因(审计用,管理员填写)")
    ip_whitelist: Mapped[str | None] = mapped_column(
        String(500), nullable=True, comment='IP 白名单(JSON 字符串数组,如 ["192.0.2.0/24"]);空表示不限'
    )
    daily_call_limit: Mapped[int | None] = mapped_column(
        Integer, nullable=True, comment="AK 维度日调用次数上限;None 表示无限制(走全局默认)"
    )
