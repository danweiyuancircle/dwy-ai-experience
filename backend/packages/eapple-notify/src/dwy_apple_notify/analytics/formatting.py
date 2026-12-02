"""中文经营摘要；不将缺失、去重人数或订阅存量当作可累计流量。"""

from datetime import timedelta
from decimal import Decimal

from .models import AnalyticsValue

_LABELS = {
    "first_downloads": "首次下载",
    "redownloads": "重新下载",
    "impressions": "曝光",
    "page_views": "产品页访问",
    "store_conversion_rate": "商店转化率",
    "sales_usd": "销售额",
    "proceeds_usd": "收益",
    "refunds_usd": "退款金额",
    "refund_count": "负购买数量（非退款总笔数）",
    "active_subscriptions": "有效订阅（含试用）",
    "auto_renewing_subscriptions": "其中开启自动续费",
    "non_renewing_subscriptions": "其中关闭自动续费",
    "paid_subscriptions": "付费订阅存量",
    "paid_offer_subscriptions": "付费优惠订阅存量",
    "free_trials": "免费试用存量",
    "paid_starts": "付费开始",
    "offer_conversions": "优惠转正",
    "renewals": "续订",
    "voluntary_churn": "主动流失",
    "involuntary_churn": "被动流失",
    "billing_issues": "账单异常存量",
    "billing_recoveries": "账单恢复",
    "trial_starts": "试用开始",
    "review_count": "评论数（UTC 创建日）",
    "low_star_reviews": "低星评论（UTC 创建日，1–2 星）",
}
_STOCKS = {
    "active_subscriptions", "auto_renewing_subscriptions", "non_renewing_subscriptions",
    "paid_subscriptions", "paid_offer_subscriptions", "free_trials", "billing_issues",
}
_NONADDITIVE = {"impressions", "page_views", "store_conversion_rate"}
_DISCOVERY_COUNTS = "App Store Discovery and Engagement Standard"
_DIMENSIONS = {
    "download_territories": "下载地区",
    "proceeds_territories": "收益地区（USD）",
    "download_sources": "获客来源",
}


def _bounded(value, limit=1800):
    encoded = str(value).replace("@", "＠").replace("\r", " ").replace("\n", " ").encode("utf-16-le")
    return (
        encoded.decode("utf-16-le")
        if len(encoded) <= limit * 2
        else encoded[: (limit - 1) * 2].decode("utf-16-le", errors="ignore") + "…"
    )


def combined_report_content(header: str, rows: list[tuple[str, str, str]]) -> str:
    """生成单条报表，为每个应用的业务指标和评分分别预留空间。"""
    budget = (2000 - len(header.encode("utf-16-le")) // 2) // len(rows) - 1
    lines = [header]
    for name, business, rating in rows:
        label = _bounded(name, max(4, min(budget // 4, 64)))
        remaining = budget - len(label.encode("utf-16-le")) // 2 - 3
        if rating:
            rating_budget = min(len(rating.encode("utf-16-le")) // 2, remaining // 2)
            business = _bounded(business, remaining - rating_budget - 1)
            body = f"{business} {_bounded(rating, rating_budget)}"
        else:
            body = _bounded(business, remaining)
        lines.append(f"{label}｜{body}")
    return "\n".join(lines)


def with_paid_user_summary(parts: list[str], summary: list[str], *, header_lines: int) -> list[str]:
    """在首段标题和统计日期之后插入账号统计，超长时按整行分页并保留标题日期。"""
    if not summary:
        return parts
    first = parts[0].split("\n")
    header = "\n".join(first[:header_lines])
    pages = [header]
    for line in [*summary, *first[header_lines:]]:
        if line == "本期暂无可展示的数据。":
            continue
        if len((pages[-1] + "\n" + line).encode("utf-16-le")) > 4000:
            pages.append(header)
        pages[-1] += "\n" + line
    return pages + parts[1:]


def _complete(snapshots, length):
    return len(snapshots) == length and all(
        right.report_date == left.report_date + timedelta(days=1)
        for left, right in zip(snapshots, snapshots[1:], strict=False)
    )


def _available(value):
    return value.status == "available" and value.value is not None


def _same_basis(values):
    return (
        bool(values)
        and all(_available(v) and v.source for v in values)
        and len({(v.source, v.currency) for v in values}) == 1
    )


def _event_counts(snapshots, key):
    return key in ("impressions", "page_views") and all(
        snap.metrics.get(key, AnalyticsValue()).source == _DISCOVERY_COUNTS for snap in snapshots
    )


def _metric(snapshots, key, weekly):
    values = [snap.metrics.get(key, AnalyticsValue()) for snap in snapshots]
    if not weekly or key in _STOCKS:
        return values[-1]
    if key in _NONADDITIVE and not _event_counts(snapshots, key):
        return AnalyticsValue(source=values[-1].source)
    if _complete(snapshots, 7) and _same_basis(values):
        return AnalyticsValue(
            value=sum((v.value for v in values), Decimal(0)),
            status="available",
            source=values[0].source,
            currency=values[0].currency,
        )
    return AnalyticsValue(status="pending" if any(v.status == "pending" for v in values) else "unavailable")


def _number(value, key):
    if key.endswith("_usd"):
        return f"USD {value.value:.2f}"
    return f"{value.value:f}" + ("%" if key == "store_conversion_rate" else "")


def _change(current, previous, *, stock=False, label="变化"):
    if not _same_basis([current, previous]):
        return ""
    delta = current.value - previous.value
    if stock:
        return f"；较期初 {delta:+f}"
    if previous.value == 0:
        return f"；{label}：基期为 0，百分比不适用"
    return f"；{label} {delta / abs(previous.value) * 100:+.1f}%"


def apple_business_digest_content(
    app_name, snapshots, *, period="daily", comparison=(), week_comparison=(), section_only=False,
) -> list[str]:
    """仅展示可用数据，每段不超过 2000 UTF-16 码元。周流量按连续完整七天累计。"""
    snapshots, previous = (
        sorted(snapshots, key=lambda s: s.report_date),
        sorted(comparison, key=lambda s: s.report_date),
    )
    previous_week = sorted(week_comparison, key=lambda s: s.report_date)
    weekly = period == "weekly"
    if period not in ("daily", "weekly") or not _complete(snapshots, 7 if weekly else 1):
        raise ValueError("Analytics digest requires a complete contiguous period")
    if len({s.app_id for s in snapshots + previous + previous_week}) != 1:
        raise ValueError("Analytics digest cannot combine applications")
    start, end = snapshots[0].report_date, snapshots[-1].report_date
    prior_length = 7 if weekly else 1
    comparable = _complete(previous, prior_length) and previous[-1].report_date == start - timedelta(days=1)
    endpoint = bool(previous) and previous[-1].report_date == start - timedelta(days=1)
    week_comparable = (
        not weekly and _complete(previous_week, 1) and previous_week[0].report_date == end - timedelta(days=7)
    )
    title = f"**【Apple 经营{'周报' if weekly else '日报'}】**"
    header_lines = [
        title,
        "应用：" + _bounded(app_name, 128),
        f"统计日：{start.isoformat()}" + (f" 至 {end.isoformat()}（连续七天）" if weekly else ""),
    ]
    lines = []
    comparison_used = week_comparison_used = money_present = False
    for key, label in _LABELS.items():
        value = _metric(snapshots, key, weekly)
        if not _available(value) or (key.endswith("_usd") and value.currency != "USD"):
            continue
        rendered = _number(value, key)
        money_present |= key.endswith("_usd")
        if _event_counts(snapshots, key):
            rendered += "（事件次数，非独立设备）"
        if weekly and key in _STOCKS:
            rendered += "（期末快照）"
        if comparable or (weekly and key in _STOCKS and endpoint):
            change = _change(value, _metric(previous, key, weekly), stock=weekly and key in _STOCKS)
            rendered += change
            comparison_used |= bool(change)
        if week_comparable:
            change = _change(value, _metric(previous_week, key, False), label="较上周同日")
            rendered += change
            week_comparison_used |= bool(change)
        lines.append(f"{label}：{rendered}")
    for key, label in _DIMENSIONS.items():
        prefix = label + " Top 3（可见部分，不代表全量覆盖）："
        dimensions = [snap.breakdowns.get(key) for snap in snapshots]
        if any(d is None for d in dimensions):
            continue
        totals = {}
        for dimension in dimensions:
            for name, count in dimension.items():
                totals[name] = totals.get(name, Decimal(0)) + count
        top = sorted(totals, key=lambda name: (-totals[name], name))[:3]
        if not top:
            continue
        top += [
            name
            for name in sorted(totals)
            if name.upper() in ("OTHER", "OTHERS", "UNKNOWN", "其他", "未知") and name not in top
        ]
        lines.append(
            prefix
            + "；".join(f"{_bounded(name, 64)} {totals[name]:f}" for name in top)
        )
    if not lines:
        lines.append("本期暂无可展示的数据。")
    if money_present:
        header_lines.append("金额：Apple 报表 USD 估算，非最终到账。")
    if comparison_used:
        lines.insert(0, f"比较期间：{previous[0].report_date} 至 {previous[-1].report_date}")
    if week_comparison_used:
        lines.insert(0, f"上周同日：{previous_week[0].report_date}")
    if section_only:
        # 一条报表空间不足时优先保留现有指标，周期和应用名由外层展示。
        return [line for line in lines if not line.startswith(("比较期间：", "上周同日："))]
    # 每段自带应用、统计日及币种，单段重试或晚到也可独立阅读。
    header = "\n".join(header_lines)
    budget = 2000 - len(header.encode("utf-16-le")) // 2 - 1
    parts, current = [], header
    for line in lines:
        line = _bounded(line, budget)
        candidate = current + "\n" + line
        if len(candidate.encode("utf-16-le")) // 2 > 2000:
            parts.append(current)
            current = header + "\n" + line
        else:
            current = candidate
    if current:
        parts.append(current)
    return parts
