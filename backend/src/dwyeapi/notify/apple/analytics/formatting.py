"""中文经营摘要；不将缺失、去重人数或订阅存量当作可累计流量。"""

import re
from collections import Counter
from collections.abc import Sequence
from datetime import date, timedelta
from decimal import Decimal
from typing import NamedTuple

from .._text import split_content
from .metrics import PAID_DURATION_KEYS
from .models import AnalyticsValue, AppleBusinessSnapshot, AppleSalesTotals, PaidUserSummary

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
_DAILY_PAID = {
    "auto_renewing_subscriptions": "自动续费开启",
    "non_renewing_subscriptions": "自动续费关闭", "sales_usd": "销售额", "proceeds_usd": "预计收益",
    "refunds_usd": "退款金额", "paid_starts": "付费开始", "renewals": "续订", "voluntary_churn": "主动流失",
}
_DAILY_ACQUISITION = {
    "first_downloads": "首次下载", "redownloads": "重新下载",
    "impressions": "曝光次数", "page_views": "产品页访问次数",
}
_DIMENSIONS = {
    "download_territories": ("下载地区", 5),
    "proceeds_territories": ("收益地区", 5),
    "download_sources": ("获客来源", 3),
}


def _bounded(value, limit=1800):
    encoded = str(value).replace("@", "＠").replace("\r", " ").replace("\n", " ").encode("utf-16-le")
    return (
        encoded.decode("utf-16-le")
        if len(encoded) <= limit * 2
        else encoded[: (limit - 1) * 2].decode("utf-16-le", errors="ignore") + "…"
    )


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


def _weekly_metric(snapshots, key):
    values = [snap.metrics.get(key, AnalyticsValue()) for snap in snapshots]
    if key in _STOCKS:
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


class _AppHistory(NamedTuple):
    paid: AppleSalesTotals | PaidUserSummary | None = None
    acquisition: dict[str, tuple[date, int]] | None = None


class _DailyApp(NamedTuple):
    app_id: str
    name: str
    snapshot: AppleBusinessSnapshot | None
    previous_week: AppleBusinessSnapshot | None = None
    rating: str = ""
    history: _AppHistory = _AppHistory()
    previous_day: AppleBusinessSnapshot | None = None


def _duration_detail(counts):
    if counts is None:
        return ""
    labels = [f"月付 {counts['month']}", f"年付 {counts['year']}"]
    if counts["other"]:
        labels.append(f"其他 {counts['other']}")
    return "（" + "，".join(labels) + "）"


def _paid_lines(counts, end, *, daily):
    if isinstance(counts, AppleSalesTotals):
        detail = _duration_detail(counts.paid_subscribers_by_duration)
        fields = (
            ("买断", counts.buyout_units, "笔"),
            ("付费订阅", counts.paid_subscribers, "人" + detail),
        )
        cutoff = "" if daily else f"（截至 {end}，PT）"
        lines = [f"累计{label}{cutoff}：{n} {unit}" for label, n, unit in fields if n is not None]
        if not lines and not daily:
            return [f"Apple 销售累计{cutoff}：暂无可用数据"]
        return lines
    lines = []
    if counts is not None and counts.current is not None:
        buyout, subscription = counts.current
        lines.append(f"期末付费用户（已记录 Apple 账号）：{buyout + subscription}"
                     f"（买断 {buyout}，仅订阅 {subscription}）")
    if counts is not None and counts.cumulative is not None:
        detail = "，".join(
            f"{label} {n}" for label, n in zip(("买断", "订阅"), counts.cumulative, strict=True)
            if n is not None
        )
        if detail:
            lines.append(f"累计付费用户（已记录 Apple 账号）：{detail}")
    return lines


def _daily_metrics(
    snapshot, previous_week=None, acquisition=None, *, end=None, app_store_id=None, paid_lines=(),
):
    lines = list(paid_lines)
    metrics = snapshot.metrics if snapshot is not None else {}
    plans = [metrics.get(key, AnalyticsValue()) for key in ("paid_subscriptions", "paid_offer_subscriptions")]
    if _same_basis(plans):
        total = sum(value.value for value in plans)
        durations = {d: metrics.get(key, AnalyticsValue()) for d, key in PAID_DURATION_KEYS.items()}
        counts = None
        if _same_basis([*plans, *durations.values()]):
            counts = {key: value.value for key, value in durations.items()}
            if sum(counts.values()) != total:
                counts = None
        lines.append(f"当前有效付费订阅：{total:f} 份" + _duration_detail(counts))
    for key, label in _DAILY_PAID.items():
        value = metrics.get(key)
        if value is not None and _available(value) and (not key.endswith("_usd") or value.currency == "USD"):
            lines.append(f"{label}：{_number(value, key)}")
    conversion_position = len(lines)
    for key, label in _DAILY_ACQUISITION.items():
        value = metrics.get(key)
        total = acquisition.get(key) if acquisition is not None else None
        cumulative_label = "累计"
        if value is not None and _available(value) and key in ("impressions", "page_views"):
            if value.source != _DISCOVERY_COUNTS:
                # Older snapshots may count devices. Name the cumulative event measure explicitly.
                cumulative_label += label
                label = label.removesuffix("次数")
        cumulative = ""
        if total is not None:
            through, count = total
            cutoff = "" if through == end else f"至 {through}"
            cumulative = f"{cumulative_label}{cutoff} {count} 次"
        if value is None or not _available(value):
            if cumulative:
                lines.append(f"{label}：{cumulative}")
            continue
        details = [cumulative] if cumulative else []
        prior = previous_week.metrics.get(key) if previous_week is not None else None
        if prior is not None and _same_basis([value, prior]):
            delta = value.value - prior.value
            if key == "redownloads":
                details.append(f"较上周同日 {delta:+f} 次")
            elif prior.value:
                details.append(f"较上周同日 {delta / abs(prior.value) * 100:+.1f}%")
        suffix = "（" + "，".join(details) + "）" if details else ""
        lines.append(f"{label}：{_number(value, key)}{suffix}")
    rankings = _rankings([snapshot]) if snapshot is not None else []
    if (lines or rankings) and app_store_id is not None and re.fullmatch(r"[0-9]{1,20}", app_store_id):
        url = f"https://appstoreconnect.apple.com/apps/{app_store_id}/appstore"
        lines.insert(conversion_position, f"下载至付费转化率：[查看 Apple 后台](<{url}>)")
    lines.extend(rankings)
    return lines


def _app_report_parts(
    header: str, rows: Sequence[tuple[str, str, list[str]]], *, summary: Sequence[str] = (),
    repeat_app_name: bool = True,
) -> list[str]:
    """按应用整块排版。超出单条消息时优先整行续页。"""
    labels = [_bounded(name, 256) for _, name, _ in rows]
    duplicates = Counter(labels)
    pages = [header + "\n\n" + "\n".join(summary) if summary else header]
    for (app_id, _, lines), label in zip(rows, labels, strict=True):
        name = f"{label}（{app_id}）" if duplicates[label] > 1 else label
        lines = [line.replace("@", "＠") for line in lines] or ["本期暂无可展示的数据。"]
        block = "\n".join([name, *lines])
        separator = "\n" if pages[-1] == header else "\n\n"
        if len((pages[-1] + separator + block).encode("utf-16-le")) <= 4000:
            pages[-1] += separator + block
            continue
        page_header = f"{header}\n{name}" if repeat_app_name else header
        budget = 2000 - len(page_header.encode("utf-16-le")) // 2 - 1
        if pages[-1] == header:
            pages[-1] = page_header
        else:
            pages.append(page_header)
        for line in lines if repeat_app_name else [name, *lines]:
            for part in split_content(line, budget) or [""]:
                candidate = pages[-1] + "\n" + part
                if len(candidate.encode("utf-16-le")) > 4000:
                    pages.append(page_header + "\n" + part)
                else:
                    pages[-1] = candidate
    return pages


def _daily_traffic(row):
    current = row.snapshot.metrics if row.snapshot else {}
    previous = row.previous_day.metrics if row.previous_day else {}
    for label, keys in (
        ("曝光次数", ("impressions",)),
        ("产品页浏览量", ("page_views",)),
        ("总下载", ("first_downloads", "redownloads")),
        ("首次下载", ("first_downloads",)),
        ("重新下载", ("redownloads",)),
    ):
        values = [current.get(key, AnalyticsValue()) for key in keys]
        if not all(_available(value) for value in values):
            yield f"{label}：暂无数据"
            continue
        count = sum(value.value for value in values)
        prior = [previous.get(key, AnalyticsValue()) for key in keys]
        change = ""
        if _same_basis(values + prior):
            delta = count - sum(value.value for value in prior)
            change = f"（较前日 {delta:+f}）"
        yield f"{label}：{count:f}{change}"


def _daily_value(snapshot, key):
    if snapshot is None:
        return "待更新"
    value = snapshot.metrics.get(key)
    if key == "proceeds_usd" and (value is None or value.status == "unavailable"):
        return "Apple 未提供当日金额"
    if value is None or not _available(value) or (key.endswith("_usd") and value.currency != "USD"):
        return "待更新"
    return _number(value, key)


def _focused_daily_parts(end, rows):
    sections = []
    for row, buyouts, has_buyouts, has_subscriptions in rows:
        snap = row.snapshot
        lines = [f"预计收益：{_daily_value(snap, 'proceeds_usd')}"]
        if has_buyouts:
            lines.append("买断：待更新" if buyouts is None else f"买断：{buyouts} 笔")
        if has_subscriptions:
            lines.append(f"新增付费订阅：{_daily_value(snap, 'paid_starts')}｜续订：{_daily_value(snap, 'renewals')}")
        refund = snap.metrics.get("refunds_usd") if snap else None
        if refund is not None and _available(refund) and refund.value and refund.currency == "USD":
            lines.append(f"退款：{_number(refund, 'refunds_usd')}")
        sections.append((row.app_id, row.name, [*lines, *_daily_traffic(row), *row.rating.splitlines()]))
    header = f"**【Apple 经营日报】**\n统计日：{end}（经营 UTC，买断 PT）"
    return _app_report_parts(header, sections)


def _daily_report_parts(end, rows):
    has_sales = any(isinstance(row.history.paid, AppleSalesTotals) for row in rows)
    basis = "经营 UTC，销售累计 PT" if has_sales else "经营 UTC"
    header = f"**【Apple 经营日报】**\n统计日：{end}（{basis}）"
    sections = []
    for row in rows:
        lines = _daily_metrics(
            row.snapshot, row.previous_week, row.history.acquisition, end=end, app_store_id=row.app_id,
            paid_lines=_paid_lines(row.history.paid, end, daily=True),
        )
        sections.append((row.app_id, row.name, [*lines, *row.rating.splitlines()]))
    return _app_report_parts(header, sections, repeat_app_name=False)


def _change(current, previous, *, stock):
    if not _same_basis([current, previous]):
        return ""
    delta = current.value - previous.value
    if stock:
        return f"；较期初 {delta:+f}"
    if previous.value == 0:
        return "；变化：基期为 0，百分比不适用"
    return f"；变化 {delta / abs(previous.value) * 100:+.1f}%"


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
    if not weekly:
        snap = snapshots[0]
        week_ago = snap.report_date - timedelta(days=7)
        prior = next((item for item in previous_week if item.report_date == week_ago), None)
        if section_only:
            return _daily_metrics(snap, prior, app_store_id=snap.app_id) or ["本期暂无可展示的数据。"]
        return _daily_report_parts(snap.report_date, [_DailyApp(snap.app_id, app_name, snap, prior)])
    start, end = snapshots[0].report_date, snapshots[-1].report_date
    endpoint = bool(previous) and previous[-1].report_date == start - timedelta(days=1)
    comparable = _complete(previous, 7) and endpoint
    header_lines = [
        "**【Apple 经营周报】**",
        "应用：" + _bounded(app_name, 128),
        f"统计日：{start} 至 {end}（连续七天）",
    ]
    lines = []
    comparison_used = money_present = False
    for key, label in _LABELS.items():
        value = _weekly_metric(snapshots, key)
        if not _available(value) or (key.endswith("_usd") and value.currency != "USD"):
            continue
        rendered = _number(value, key)
        money_present |= key.endswith("_usd")
        if _event_counts(snapshots, key):
            rendered += "（事件次数，非独立设备）"
        if key in _STOCKS:
            rendered += "（期末快照）"
        if comparable or (key in _STOCKS and endpoint):
            change = _change(value, _weekly_metric(previous, key), stock=key in _STOCKS)
            rendered += change
            comparison_used |= bool(change)
        lines.append(f"{label}：{rendered}")
    lines.extend(_rankings(snapshots))
    if not lines:
        lines.append("本期暂无可展示的数据。")
    if money_present:
        header_lines.append("金额：Apple 报表 USD 估算，非最终到账。")
    if comparison_used:
        lines.insert(0, f"比较期间：{previous[0].report_date} 至 {previous[-1].report_date}")
    if section_only:
        return [line for line in lines if not line.startswith("比较期间：")]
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
    parts.append(current)
    return parts


def _rankings(snapshots):
    lines = []
    for key, (label, limit) in _DIMENSIONS.items():
        prefix = f"{label} Top {limit}："
        dimensions = [snap.breakdowns.get(key) for snap in snapshots]
        if any(d is None for d in dimensions):
            continue
        totals = {}
        for dimension in dimensions:
            for name, count in dimension.items():
                totals[name] = totals.get(name, Decimal(0)) + count
        top = sorted(totals, key=lambda name: (-totals[name], name))[:limit]
        if not top:
            continue
        if key == "download_sources":
            top += [
                name for name in sorted(totals)
                if name.upper() in ("OTHER", "OTHERS", "UNKNOWN", "其他", "未知") and name not in top
            ]
        lines.append(
            prefix
            + "；".join(f"{_bounded(name, 64)} {totals[name]:f}" for name in top)
        )
    return lines
