"""精确日期对比与固定日报文本；不将累计均分差解释为新增评分。"""

import calendar
from datetime import date, datetime, timedelta
from decimal import Decimal
from zoneinfo import ZoneInfo

from .._text import split_content as split_content


def comparison_dates(day: date) -> dict[str, date]:
    """日/周取精确日期；月取上月同日并按当月天数截断。"""
    previous_month = day.replace(day=1) - timedelta(days=1)
    monthly = previous_month.replace(
        day=min(
            day.day,
            calendar.monthrange(
                previous_month.year,
                previous_month.month,
            )[1],
        )
    )
    return {"日": day - timedelta(days=1), "周": day - timedelta(days=7), "月": monthly}


def _average_change(current: float, previous: float) -> str:
    difference = Decimal(str(current)) - Decimal(str(previous))
    if difference != 0 and difference.quantize(Decimal("0.01")) == 0:
        return "变化小于显示精度"
    return f"{difference:+.2f}"


def _rating_changes(territories, period, current, previous):
    lines = []
    for territory in territories:
        value, prior = current.get(territory), previous.get(territory)
        name = territory.upper()
        if value is None:
            lines.append(f"{name}：评分暂不可用")
            continue
        change = f"暂无对比｜当前评分：{value.average:.2f} 分，评分人数：{value.count}"
        if prior is not None:
            average = _average_change(value.average, prior.average)
            change = (
                f"评分数 {value.count - prior.count:+d}，均分变化 {average}"
                f"｜当前评分：{value.average:.2f} 分，评分人数：{value.count}"
            )
        if period == "monthly":
            change += f"｜累计 {value.count} 条，平均 {value.average:.2f} 分"
        lines.append(f"{name}：{change}")
    return lines


def _baseline(day, period):
    if period == "monthly":
        return day.replace(day=1) - timedelta(days=1)
    return day - timedelta(days=7 if period == "weekly" else 1)


async def rating_report_summary(
    store, config, app_id: str, period: str, end: date, now: datetime,
) -> str | None:
    """读取该期评分。返回 None 表示日报仍在等待当天快照，空字符串表示应用未配置评分。"""
    if app_id not in config.apps:
        return ""
    local_now = now.astimezone(ZoneInfo(config.timezone))
    daily = period == "daily"
    day = end
    current = await store.load(config.timezone, app_id, day)
    if daily and day == local_now.date() and not current:
        due = local_now.replace(hour=config.send_hour, minute=config.send_minute, second=0, microsecond=0)
        # 给独立采集的租约重试留出时间，同时在经营报表时区换日前结束等待。
        if local_now < due + timedelta(minutes=15) and (now.hour, now.minute) < (23, 55):
            return None
    if config.periodic_reports:
        previous = await store.load(config.timezone, app_id, _baseline(day, period))
        changes = _rating_changes(config.territories, period, current, previous)
        return "\n".join([f"评分（{day}）", *changes])
    if daily:
        lines = [
            f"{territory.upper()}：{value.average:.2f} 分（{value.count} 条）"
            for territory in config.territories if (value := current.get(territory)) is not None
        ]
        return "\n".join([f"评分（采集 {day}）", *lines]) if lines else ""
    baseline = day - timedelta(days=7)
    if period == "monthly":
        baseline = day.replace(day=1) - timedelta(days=1)
    previous = await store.load(config.timezone, app_id, baseline) if current else {}
    parts = []
    for territory in config.territories:
        name, value = territory.upper(), current.get(territory)
        if value is None:
            parts.append(f"{name}：暂不可用")
            continue
        prior = previous.get(territory)
        change = "暂无对比"
        if prior is not None:
            average_change = _average_change(value.average, prior.average)
            change = f"较上期 {value.count - prior.count:+d} 条，均分 {average_change}"
        parts.append(f"{name}：{value.average:.2f} 分（{value.count} 条，{change}）")
    return "\n".join([f"评分（期末 {day}）", *parts])


def digest_content(
    config, day: date, collected_at: int, current: dict, history: dict, seen_scopes: set[tuple[str, str]],
    *, app_id: str,
) -> str:
    """生成指定应用的各地区评分日报；缺日不借用最近快照，不把失败写成零。"""
    actual = datetime.fromtimestamp(collected_at, ZoneInfo(config.timezone))
    parts = [
        f"每日评分日报 · {day.isoformat()}",
        f"实际采集时间：{actual.isoformat(timespec='seconds')}（{config.timezone}）",
    ]
    if actual.date() > day:
        parts.append("采集跨日，本轮数据不可用。")
    app_name = config.apps[app_id].name
    for territory in config.territories:
        parts.append(f"\n{app_name} · {territory}")
        value = current[(app_id, territory)]
        if value is None:
            parts.append("数据暂不可用；未使用旧值或零值替代今日评分。")
            continue
        parts.append(f"当前评分总数：{value.count}，平均评分：{value.average:.2f}")
        if (app_id, territory) not in seen_scopes:
            parts.append("首次采集，暂无对比。")
        for label, baseline_day in comparison_dates(day).items():
            baseline = history.get((app_id, territory, baseline_day.isoformat()))
            reference = f"（对比 {baseline_day.isoformat()}）"
            if baseline is None:
                parts.append(f"{label}变化：暂无历史数据{reference}")
                continue
            if baseline["status"] != "ok":
                parts.append(f"{label}变化：基准日采集失败{reference}")
                continue
            average = _average_change(value.average, baseline["average"])
            parts.append(
                f"{label}变化：评分数净变化 {value.count - baseline['count']:+d}，"
                f"均分 {average}{reference}"
            )
    parts.append(
        "\n统计口径：各地区全部评分，含仅打星和文字评价附带的星级；"
        "均分变化为累计均分之差，不能识别每次仅打星评分。"
    )
    return "\n".join(parts)
