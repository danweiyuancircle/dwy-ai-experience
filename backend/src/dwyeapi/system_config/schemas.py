"""配置中心管理接口的请求和响应。

value 是 JSON 标量,具体 Python 类型由该行 value_type 决定,所以用 Any。
"""

from typing import Any

from pydantic import BaseModel, Field


class ConfigHighlight(BaseModel):
    """卡片上的一条当前值。已经换成管理员能读的单位。"""

    label: str = Field(max_length=64, description="字段中文名")
    text: str = Field(max_length=80, description="当前值,如 15 分钟、500 MB、开")


class ConfigGroupBrief(BaseModel):
    """配置中心场景列表项。"""

    group_key: str = Field(max_length=128, description="场景 key")
    group_title: str = Field(max_length=64, description="场景中文名")
    group_description: str = Field(max_length=500, description="场景说明")
    group_purpose: str = Field(max_length=1000, description="作用")
    group_scene: str = Field(max_length=1000, description="使用场景")
    group_impact: str = Field(max_length=1000, description="影响范围")
    group_level: str = Field(max_length=32, description="级别,如 接入/安全/数据")
    group_kind: str = Field(max_length=32, description="种类,如 SDK/限流")
    level_sort: int = Field(description="级别排序")
    kind_sort: int = Field(description="种类排序")
    item_count: int = Field(ge=0, description="该场景下配置项数量")
    group_advanced: bool = Field(description="高级设置,列表里默认折叠")
    confirm_on_save: bool = Field(description="保存前再用影响文案确认")
    updated_at: str = Field(description="组内最近一次修改的 ISO 时间")
    highlights: list[ConfigHighlight] = Field(description="卡片上展示的当前值,最多 3 条")


class ConfigGroupListPayload(BaseModel):
    """配置场景列表信封。"""

    items: list[ConfigGroupBrief] = Field(description="场景列表")


class ConfigFieldRow(BaseModel):
    """配置中心组内一行。"""

    group_key: str = Field(max_length=128, description="场景 key")
    field_key: str = Field(max_length=64, description="字段名")
    label: str = Field(max_length=64, description="中文名")
    help: str = Field(max_length=500, description="说明")
    value_type: str = Field(max_length=16, description="int/float/string/bool/enum")
    value: Any = Field(description="当前值")
    default_value: Any = Field(description="默认值")
    min_value: float | None = Field(default=None, description="数值下限")
    max_value: float | None = Field(default=None, description="数值上限")
    max_length: int | None = Field(default=None, description="字符串长度上限")
    enum_options: list[str] | None = Field(default=None, description="enum 选项")
    unit: str = Field(max_length=32, description="单位")
    required: bool = Field(description="是否必填")
    sort_order: int = Field(description="组内顺序")
    updated_at: str = Field(description="最后更新 ISO")


class ConfigGroupDetail(BaseModel):
    """一个场景及其字段。"""

    group_key: str = Field(max_length=128, description="场景 key")
    group_title: str = Field(max_length=64, description="场景中文名")
    group_description: str = Field(max_length=500, description="场景说明")
    items: list[ConfigFieldRow] = Field(description="组内配置项,按 sort_order")


class ConfigFieldUpdate(BaseModel):
    """PATCH 单字段请求体。"""

    value: Any = Field(description="新值,类型必须与该行 value_type 一致")


class ConfigFieldChange(BaseModel):
    """整组保存里的一项。"""

    field_key: str = Field(min_length=1, max_length=64, description="字段名")
    value: Any = Field(description="新值,类型必须与该行 value_type 一致")


class ConfigGroupUpdate(BaseModel):
    """一次保存一个场景里改过的字段。校验全过才落库。"""

    items: list[ConfigFieldChange] = Field(min_length=1, max_length=40, description="改过的字段")
