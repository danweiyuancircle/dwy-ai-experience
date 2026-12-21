"""每个应用或请求上下文独立解析的公告展示策略。"""

from typing import Literal, Self

from pydantic import BaseModel, ConfigDict, Field, model_validator


class AnnouncementConfig(BaseModel):
    """限制公开列表长度和展示优先级,不改变管理端数据。"""

    model_config = ConfigDict(extra="forbid", frozen=True)
    max_active_returned: int = Field(default=20, ge=1, le=100)
    level_priority: tuple[Literal["maintenance", "warning", "info"], ...] = Field(
        default=("maintenance", "warning", "info"), min_length=3, max_length=3
    )

    @model_validator(mode="after")
    def unique_levels(self) -> Self:
        """每个等级只允许出现一次。"""
        if len(set(self.level_priority)) != len(self.level_priority):
            raise ValueError("公告等级不能重复")
        return self
