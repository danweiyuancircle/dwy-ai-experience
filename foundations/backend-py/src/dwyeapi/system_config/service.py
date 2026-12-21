"""配置中心读写:按场景列出,逐字段改 value。

PATCH 后按 group_key 拼 dict 写穿 Redis。未配置缓存时只写数据库。
"""

import json

from pydantic import BaseModel, ValidationError
from redis.exceptions import RedisError
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from dwyeapi.exceptions import BusinessError, NotFoundError
from dwyeapi.logger import get_logger

from .cache import ConfigCache
from .models import (
    SystemConfigItem,
    load_group_values,
    validate_item_value,
)
from .schemas import (
    ConfigFieldChange,
    ConfigFieldRow,
    ConfigGroupBrief,
    ConfigGroupDetail,
    ConfigHighlight,
)

logger = get_logger(__name__)

# 卡片上最多带几条当前值。整组仍以项数表示,避免限流八项挤在一张卡上。

_MINUTE = 60
_HOUR = 3600
_DAY = 86400
_KB = 1024
_MB = 1024**2
_GB = 1024**3


def format_config_display(value: object, unit: str, value_type: str) -> str:
    """把存库值收成管理员能读的一句。

    秒按整分、整小时、整天收。字节按 1024 收成 KB/MB/GB。空字符串是未设置。

    Args:
        value (object): 当前值。示例:``900``。
        unit (str): 行上的单位。示例:``"秒"``。
        value_type (str): 枚举 ``int/float/string/bool/enum``。示例:``"int"``。
    Returns:
        str: 展示文案。示例:``"15 分钟"``。
    """
    if value is None or value == "":
        return "未设置"
    if value_type == "bool" or isinstance(value, bool):
        return "开" if value else "关"
    if unit == "秒" and isinstance(value, int):
        return _format_seconds(value)
    if unit == "字节" and isinstance(value, int):
        return _format_bytes(value)
    text = f"{value:g}" if isinstance(value, float) else str(value)
    if unit:
        return f"{text} {unit}"
    return text


def _format_seconds(seconds: int) -> str:
    """整档才升单位,90 秒仍写 90 秒,避免 1.5 分钟。"""
    if seconds >= _DAY and seconds % _DAY == 0:
        return f"{seconds // _DAY} 天"
    if seconds >= _HOUR and seconds % _HOUR == 0:
        return f"{seconds // _HOUR} 小时"
    if seconds >= _MINUTE and seconds % _MINUTE == 0:
        return f"{seconds // _MINUTE} 分钟"
    return f"{seconds} 秒"


def _format_bytes(size: int) -> str:
    """整除才用大单位。不能整除时保留两位并去掉末尾 0。"""
    for name, div in (("GB", _GB), ("MB", _MB), ("KB", _KB)):
        if size >= div and size % div == 0:
            return f"{size // div} {name}"
        if size >= div:
            text = f"{size / div:.2f}".rstrip("0").rstrip(".")
            return f"{text} {name}"
    return f"{size} B"


def _to_row(item: SystemConfigItem) -> ConfigFieldRow:
    """ORM → 响应。"""
    return ConfigFieldRow(
        group_key=item.group_key,
        field_key=item.field_key,
        label=item.label,
        help=item.help,
        value_type=item.value_type,
        value=item.value,
        default_value=item.default_value,
        min_value=item.min_value,
        max_value=item.max_value,
        max_length=item.max_length,
        enum_options=item.enum_options,
        unit=item.unit,
        required=item.required,
        sort_order=item.sort_order,
        updated_at=item.updated_at.isoformat(),
    )


async def fetch_config_groups(db: AsyncSession, highlight_limit: int, keys: tuple[str, ...]) -> list[ConfigGroupBrief]:
    """查出要出现在配置中心的场景。

    专页已经能改的组不进列表。摘要按应用策略裁剪。

    Args:
        db (AsyncSession): 数据库会话。
        highlight_limit: 卡片摘要数量。
        keys: 宿主明确开放的配置组。
    Returns:
        list[ConfigGroupBrief]: 按级别、种类、key 排序。
    """
    rows = (
        await db.scalars(
            select(SystemConfigItem)
            .where(SystemConfigItem.group_listed.is_(True), SystemConfigItem.group_key.in_(keys))
            .order_by(
                SystemConfigItem.level_sort,
                SystemConfigItem.kind_sort,
                SystemConfigItem.group_key,
                SystemConfigItem.sort_order,
            )
        )
    ).all()
    return [_to_brief(items, highlight_limit) for items in _bucket(rows)]


async def fetch_config_group(db: AsyncSession, group_key: str) -> ConfigGroupDetail:
    """查出一个场景的字段。

    Args:
        db (AsyncSession): 数据库会话。
        group_key (str): 场景 key。长度 ``[1, 128]``。示例:``"auth.rate_limits"``。
    Returns:
        ConfigGroupDetail: 场景 + 字段。
    Raises:
        NotFoundError: 场景不存在。
    """
    rows = (
        await db.scalars(
            select(SystemConfigItem)
            .where(SystemConfigItem.group_key == group_key)
            .order_by(SystemConfigItem.sort_order)
        )
    ).all()
    if not rows:
        raise NotFoundError(f"配置场景 '{group_key}' 不存在")
    first = rows[0]
    return ConfigGroupDetail(
        group_key=first.group_key,
        group_title=first.group_title,
        group_description=first.group_description,
        items=[_to_row(r) for r in rows],
    )


async def patch_config_group_values(
    db: AsyncSession,
    group_key: str,
    changes: list[ConfigFieldChange],
    *,
    model: type[BaseModel],
    cache: ConfigCache | None,
) -> ConfigGroupDetail:
    """一次改一个场景里的若干字段。有一项不合法就整组不写。

    Args:
        db (AsyncSession): 数据库会话。
        group_key (str): 场景 key。长度 ``[1, 128]``。示例:``"sdk.gate"``。
        model: 宿主注册的整组校验模型。
        cache: 当前应用的缓存实例。
        changes (list[ConfigFieldChange]): 改过的字段。长度 ``[1, 40]``。
    Returns:
        ConfigGroupDetail: 保存后的场景。
    Raises:
        NotFoundError: 场景或字段不存在。
        BusinessError: 类型、越界,或同一次提交了重复字段。
    """
    rows = (
        await db.scalars(
            select(SystemConfigItem)
            .where(SystemConfigItem.group_key == group_key)
            .order_by(SystemConfigItem.sort_order)
            .with_for_update()
        )
    ).all()
    if not rows:
        raise NotFoundError(f"配置场景 '{group_key}' 不存在")
    by_key = {row.field_key: row for row in rows}
    pending: list[tuple[SystemConfigItem, object]] = []
    seen: set[str] = set()
    for change in changes:
        if change.field_key in seen:
            raise BusinessError(f"字段 {change.field_key} 重复提交", "CONFIG_VALIDATION_FAILED")
        seen.add(change.field_key)
        item = by_key.get(change.field_key)
        if item is None:
            raise NotFoundError(f"配置项 '{group_key}.{change.field_key}' 不存在")
        pending.append((item, validate_item_value(item, change.value)))
    values = {row.field_key: row.value for row in rows}
    values.update((item.field_key, value) for item, value in pending)
    if values.keys() - model.model_fields.keys():
        raise BusinessError("配置包含未注册字段", "CONFIG_VALIDATION_FAILED")
    try:
        model.model_validate(values)
    except ValidationError as exc:
        raise BusinessError("配置不符合应用约束", "CONFIG_VALIDATION_FAILED") from exc
    for item, value in pending:
        item.value = value
    await db.commit()
    if cache is not None:
        await _write_group_cache(group_key, db, cache)
    return await fetch_config_group(db, group_key)


def _bucket(rows: list[SystemConfigItem]) -> list[list[SystemConfigItem]]:
    """按出现顺序把同一场景的行收成一组。查询已经排过序。"""
    groups: list[list[SystemConfigItem]] = []
    current: list[SystemConfigItem] = []
    current_key = ""
    for row in rows:
        if row.group_key != current_key:
            if current:
                groups.append(current)
            current = [row]
            current_key = row.group_key
            continue
        current.append(row)
    if current:
        groups.append(current)
    return groups


def _to_brief(items: list[SystemConfigItem], highlight_limit: int) -> ConfigGroupBrief:
    """一组行收成一张卡片。当前值只取前几条。"""
    first = items[0]
    latest = max(item.updated_at for item in items)
    highlights = [
        ConfigHighlight(
            label=item.label,
            text=format_config_display(item.value, item.unit, item.value_type),
        )
        for item in items[:highlight_limit]
    ]
    return ConfigGroupBrief(
        group_key=first.group_key,
        group_title=first.group_title,
        group_description=first.group_description,
        group_purpose=first.group_purpose,
        group_scene=first.group_scene,
        group_impact=first.group_impact,
        group_level=first.group_level,
        group_kind=first.group_kind,
        level_sort=first.level_sort,
        kind_sort=first.kind_sort,
        item_count=len(items),
        group_advanced=first.group_advanced,
        confirm_on_save=first.confirm_on_save,
        updated_at=latest.isoformat(),
        highlights=highlights,
    )


async def _write_group_cache(group_key: str, db: AsyncSession, cache: ConfigCache) -> None:
    """拼组 JSON 写穿缓存。SET 失败则 DEL。"""
    data = await load_group_values(db, group_key)
    if data is None:
        await cache.invalidate_cached_config(group_key)
        return
    payload = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    try:
        await cache.write_cached_config(group_key, payload)
    except RedisError as e:
        logger.warning("配置缓存写穿失败 %s,降级 DEL:%s", group_key, e)
        await cache.invalidate_cached_config(group_key)
