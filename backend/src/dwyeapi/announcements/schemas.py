"""公告模块 Pydantic Schema。"""

from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, NaiveDatetime


class AnnouncementResponse(BaseModel):
    """公告信息响应。

    对外只暴露 uuid,不暴露自增 id。
    """

    uuid: str
    title: str
    content: str
    level: str
    published_at: datetime
    expired_at: datetime

    model_config = ConfigDict(from_attributes=True)


_ANNOUNCEMENT_TITLE_MAX = 100
_ANNOUNCEMENT_CONTENT_MAX = 5000


class AnnouncementAdminResponse(BaseModel):
    """公告管理视图响应(含 is_active 与时间窗,对外 uuid)。"""

    uuid: str = Field(description="公告对外标识")
    title: str = Field(description="标题")
    content: str = Field(description="正文")
    level: Literal["info", "warning", "maintenance"] = Field(description="级别:info / warning / maintenance")
    published_at: NaiveDatetime = Field(description="生效时间(含)")
    expired_at: NaiveDatetime = Field(description="过期时间(不含)")
    is_active: bool = Field(description="是否启用")
    created_at: datetime = Field(description="创建时间")

    model_config = ConfigDict(from_attributes=True)


class AnnouncementCreateRequest(BaseModel):
    """创建公告。"""

    title: str = Field(min_length=1, max_length=_ANNOUNCEMENT_TITLE_MAX, description="标题")
    content: str = Field(min_length=1, max_length=_ANNOUNCEMENT_CONTENT_MAX, description="正文")
    level: Literal["info", "warning", "maintenance"] = Field(
        default="info", max_length=16, description="级别:info / warning / maintenance"
    )
    published_at: NaiveDatetime = Field(description="生效时间(含)")
    expired_at: NaiveDatetime = Field(description="过期时间(不含)")


class AnnouncementUpdateRequest(BaseModel):
    """更新公告(PATCH,全字段可选)。"""

    title: str | None = Field(default=None, min_length=1, max_length=_ANNOUNCEMENT_TITLE_MAX, description="标题")
    content: str | None = Field(default=None, min_length=1, max_length=_ANNOUNCEMENT_CONTENT_MAX, description="正文")
    level: Literal["info", "warning", "maintenance"] | None = Field(default=None, max_length=16, description="级别")
    published_at: NaiveDatetime | None = Field(default=None, description="生效时间")
    expired_at: NaiveDatetime | None = Field(default=None, description="过期时间")
    is_active: bool | None = Field(default=None, description="上架 / 下架")
