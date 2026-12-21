"""系统配置项 -- 一行一个字段,group_key 标识场景。

运营改的是 value;label / help / 边界由 seed 写入,重跑 seed 更新元数据但不覆盖 value。
业务读路径按 group_key 拼成 dict,再走 pydantic。
"""

from typing import Any

from sqlalchemy import JSON, Boolean, CheckConstraint, Float, Integer, String, UniqueConstraint, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import Mapped, mapped_column

from dwyeapi.database import Base, TimestampMixin
from dwyeapi.exceptions import BusinessError

# 允许的 value_type。前端按此选控件。
VALUE_TYPES = frozenset({"int", "float", "string", "bool", "enum"})


class SystemConfigItem(Base, TimestampMixin):
    """单条可配项。group_key 必填,同一场景多项共用。"""

    __tablename__ = "system_config_items"
    __table_args__ = (
        UniqueConstraint("group_key", "field_key", name="uq_syscfg_item_group_field"),
        CheckConstraint("length(group_key) > 0", name="ck_syscfg_item_group_key_nonempty"),
        CheckConstraint("length(field_key) > 0", name="ck_syscfg_item_field_key_nonempty"),
    )

    id: Mapped[int] = mapped_column(primary_key=True, comment="配置项 ID")
    group_key: Mapped[str] = mapped_column(String(128), index=True, comment="场景 key,如 auth.rate_limits")
    group_title: Mapped[str] = mapped_column(String(64), comment="场景中文名,列表展示")
    group_description: Mapped[str] = mapped_column(String(500), default="", comment="场景说明")
    group_purpose: Mapped[str] = mapped_column(String(1000), default="", comment="这组配置干什么")
    group_scene: Mapped[str] = mapped_column(String(1000), default="", comment="什么时候改")
    group_impact: Mapped[str] = mapped_column(String(1000), default="", comment="改错会影响谁")
    group_level: Mapped[str] = mapped_column(String(32), default="", comment="级别,如 接入/安全/数据/计费/运营")
    group_kind: Mapped[str] = mapped_column(String(32), default="", comment="种类,如 SDK/限流/预估")
    level_sort: Mapped[int] = mapped_column(Integer, default=0, comment="级别排序,升序")
    kind_sort: Mapped[int] = mapped_column(Integer, default=0, comment="同级别内种类排序,升序")
    group_advanced: Mapped[bool] = mapped_column(
        Boolean, default=False, comment="高级设置。控制台默认折叠,给查内部参数的人"
    )
    group_listed: Mapped[bool] = mapped_column(
        Boolean, default=True, comment="是否出现在配置中心。已有专页的组关掉,避免两处改同一项"
    )
    confirm_on_save: Mapped[bool] = mapped_column(
        Boolean, default=False, comment="保存前再用影响文案确认一次。版本、地址、单价、限流"
    )
    field_key: Mapped[str] = mapped_column(String(64), comment="组内字段名,拼 dict 的键")
    label: Mapped[str] = mapped_column(String(64), comment="字段中文名")
    help: Mapped[str] = mapped_column(String(500), default="", comment="为什么改、改错的后果")
    value_type: Mapped[str] = mapped_column(String(16), comment="int/float/string/bool/enum")
    value: Mapped[Any] = mapped_column(JSON, comment="当前值,JSON 标量")
    default_value: Mapped[Any] = mapped_column(JSON, comment="seed 默认值,恢复默认用")
    min_value: Mapped[float | None] = mapped_column(Float, nullable=True, default=None, comment="数值下限")
    max_value: Mapped[float | None] = mapped_column(Float, nullable=True, default=None, comment="数值上限")
    max_length: Mapped[int | None] = mapped_column(Integer, nullable=True, default=None, comment="字符串长度上限")
    enum_options: Mapped[list[str] | None] = mapped_column(JSON, nullable=True, default=None, comment="enum 可选值")
    unit: Mapped[str] = mapped_column(String(32), default="", comment="展示单位,如 秒/字节")
    sort_order: Mapped[int] = mapped_column(Integer, default=0, comment="组内顺序,升序")
    required: Mapped[bool] = mapped_column(Boolean, default=True, comment="是否必填")


async def load_group_values(db: AsyncSession, group_key: str) -> dict[str, Any] | None:
    """按场景拼 {field_key: value}。无行返回 None。

    Args:
        db (AsyncSession): 数据库会话。
        group_key (str): 场景 key。长度 ``[1, 128]``。示例:``"auth.rate_limits"``。
    Returns:
        dict[str, Any] | None: 字段字典;场景不存在为 None。
    """
    rows = (
        await db.scalars(
            select(SystemConfigItem)
            .where(SystemConfigItem.group_key == group_key)
            .order_by(SystemConfigItem.sort_order)
        )
    ).all()
    if not rows:
        return None
    return {row.field_key: row.value for row in rows}


def validate_item_value(item: SystemConfigItem, value: Any) -> Any:
    """按行上的类型与边界校验提交值。

    Args:
        item (SystemConfigItem): 已落库的配置行。
        value (Any): 请求里的新值。示例:``5``。
    Returns:
        Any: 通过校验的值。
    Raises:
        BusinessError: 类型或越界。
    """
    label = item.label
    vtype = item.value_type
    if vtype == "int":
        if not isinstance(value, int) or isinstance(value, bool):
            raise BusinessError(f"{label} 必须为整数", "CONFIG_VALIDATION_FAILED")
        _check_num_bounds(label, float(value), item)
        return value
    if vtype == "float":
        if not isinstance(value, (int, float)) or isinstance(value, bool):
            raise BusinessError(f"{label} 必须为数字", "CONFIG_VALIDATION_FAILED")
        _check_num_bounds(label, float(value), item)
        return float(value)
    if vtype == "bool":
        if not isinstance(value, bool):
            raise BusinessError(f"{label} 必须为布尔值", "CONFIG_VALIDATION_FAILED")
        return value
    if vtype == "enum":
        if not isinstance(value, str):
            raise BusinessError(f"{label} 必须为字符串", "CONFIG_VALIDATION_FAILED")
        options = item.enum_options or []
        if value not in options:
            raise BusinessError(f"{label} 必须是 {options} 之一", "CONFIG_VALIDATION_FAILED")
        return value
    if vtype == "string":
        if not isinstance(value, str):
            raise BusinessError(f"{label} 必须为字符串", "CONFIG_VALIDATION_FAILED")
        if item.required and value == "":
            raise BusinessError(f"{label} 必填", "CONFIG_VALIDATION_FAILED")
        if item.max_length is not None and len(value) > item.max_length:
            raise BusinessError(f"{label} 长度不能超过 {item.max_length}", "CONFIG_VALIDATION_FAILED")
        return value
    raise BusinessError(f"{label} 类型 {vtype} 不支持", "CONFIG_VALIDATION_FAILED")


def _check_num_bounds(label: str, number: float, item: SystemConfigItem) -> None:
    """数值 min/max。

    Args:
        label (str): 字段中文名。示例:``"单行字节数"``。
        number (float): 已转成 float 的提交值。示例:``70.0``。
        item (SystemConfigItem): 含 min_value / max_value 的行。
    """
    if item.min_value is not None and number < item.min_value:
        raise BusinessError(f"{label} 不能小于 {item.min_value:g}", "CONFIG_VALIDATION_FAILED")
    if item.max_value is not None and number > item.max_value:
        raise BusinessError(f"{label} 不能大于 {item.max_value:g}", "CONFIG_VALIDATION_FAILED")
