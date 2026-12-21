"""Apple 购买报表的完整 UTC 周期及金额展示。"""

from datetime import date, timedelta
from decimal import Decimal

from .formatting import _app_report_parts
from .models import AppleBusinessSnapshot

_METRICS = ("sales_usd", "refunds_usd", "proceeds_usd")
_LABELS = ("销售额（退款前）", "退款额", "开发者预估净收益")
_DAY = timedelta(days=1)
_WEEK = timedelta(days=7)


def revenue_periods(today: date):
    """按 Apple 发布日返回最新可用期间、前一期起点和应发布日期。"""
    monday = today - timedelta(days=(today.weekday() - 4) % 7 + 4)
    month = (today - timedelta(days=4)).replace(day=1)
    previous_month = (month - _DAY).replace(day=1)
    yield "weekly", monday - _WEEK, monday - _DAY, monday - 2 * _WEEK, monday + 4 * _DAY
    yield "monthly", previous_month, month - _DAY, (previous_month - _DAY).replace(day=1), month + 4 * _DAY


def revenue_amounts(snapshot: AppleBusinessSnapshot) -> tuple[Decimal, Decimal, Decimal] | None:
    """缺少任何金额时返回 None；退款不得在净收益中重复扣除。"""
    metrics = [snapshot.metrics.get(key) for key in _METRICS]
    if any(v is None or v.status != "available" or v.currency != "USD" or v.value is None for v in metrics):
        return None
    net_sales, refunds, proceeds = (v.value for v in metrics)
    return net_sales + refunds, refunds, proceeds


def revenue_content(
    period, start, end, app_id, name, current, previous, history, *, rating=None,
) -> list[str]:
    """逐行展示单个应用的累计数据、金额与评分。"""
    title = "**【Apple 收入周报】**" if period == "weekly" else "**【Apple 经营月报】**"
    header = f"{title}\n{start} 至 {end}（UTC）｜USD"
    lines = list(history)
    if current is None:
        lines.append("数据未提供")
    else:
        for index, (label, value) in enumerate(zip(_LABELS, current, strict=True)):
            change = f"（较上期 {value - previous[index]:+,.2f}）" if previous is not None else ""
            lines.append(f"{label}：USD {value:,.2f}{change}")
    if rating:
        lines.extend(rating.splitlines())
    return _app_report_parts(header, [(app_id, name, lines)])
