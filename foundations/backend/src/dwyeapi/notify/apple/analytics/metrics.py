"""Aggregate verified Apple Analytics report fields; unique people are never summed."""

from datetime import date
from decimal import Decimal, InvalidOperation

from .models import AnalyticsCollectionError, AnalyticsValue, AppleBusinessSnapshot

DOWNLOADS = "App Downloads Standard"
DISCOVERY = "App Store Discovery and Engagement Standard"
PURCHASES = "App Store Purchases Standard"
STATE = "App Store Subscription State Report Standard"
EVENTS = "App Store Subscription Event Report Standard"
REPORT_NAMES = (DOWNLOADS, DISCOVERY, PURCHASES, STATE, EVENTS)
PAID_DURATION_KEYS = {
    "month": "active_paid_monthly_subscriptions",
    "year": "active_paid_yearly_subscriptions",
    "other": "active_paid_other_subscriptions",
}
METRIC_KEYS = (
    "first_downloads",
    "redownloads",
    "impressions",
    "page_views",
    "store_conversion_rate",
    "sales_usd",
    "proceeds_usd",
    "refunds_usd",
    "refund_count",
    "active_subscriptions",
    "auto_renewing_subscriptions",
    "non_renewing_subscriptions",
    "paid_subscriptions",
    "paid_offer_subscriptions",
    *PAID_DURATION_KEYS.values(),
    "free_trials",
    "paid_starts",
    "offer_conversions",
    "renewals",
    "voluntary_churn",
    "involuntary_churn",
    "billing_issues",
    "billing_recoveries",
    "trial_starts",
)
_RENEWAL_KEYS = ("auto_renewing_subscriptions", "non_renewing_subscriptions")
_GROUPS = {
    DOWNLOADS: ("first_downloads", "redownloads"),
    DISCOVERY: ("impressions", "page_views"),
    PURCHASES: ("sales_usd", "proceeds_usd", "refunds_usd", "refund_count"),
    STATE: (
        "active_subscriptions",
        *_RENEWAL_KEYS,
        "paid_subscriptions",
        "paid_offer_subscriptions",
        *PAID_DURATION_KEYS.values(),
        "free_trials",
        "billing_issues",
    ),
    EVENTS: (
        "paid_starts",
        "offer_conversions",
        "renewals",
        "voluntary_churn",
        "involuntary_churn",
        "billing_recoveries",
        "trial_starts",
    ),
}
_EVENT_GROUPS = {
    "offer starts",
    "offer renewals",
    "paid subscriptions from offers",
    "paid subscription starts",
    "renewals",
    "commitment-based payments",
    "entered billing issue",
    "recoveries from billing issue",
    "involuntary churn",
    "voluntary churn",
    "exits",
    "extensions",
}
_PAID_PLAN_STATES = {"Full price", "Preserved price", "Contingent price"}
_ACTIVE_STATES = _PAID_PLAN_STATES | {"Free trials", "Paid offers"}
_STATES = _ACTIVE_STATES | {
    "Grace period",
    "Billing retry",
    "Suspended",
    "Voluntarily churned",
    "Involuntarily churned",
    "Voluntary churn",
    "Involuntary churn",
}


def subscription_duration(value: str | None) -> str | None:
    """将 Apple 标准订阅时长归入月、年或其他已知周期；未知值不能作为其他。"""
    return {
        "1 month": "month", "1 year": "year", "7 days": "other", "1 week": "other",
        "2 months": "other", "3 months": "other", "6 months": "other",
    }.get(value.strip().casefold()) if value else None


def _number(row: dict[str, str], name: str, *, integer: bool = False, negative: bool = False) -> Decimal:
    try:
        raw = row[name]
        if not isinstance(raw, str) or not 1 <= len(raw) <= 64:
            raise ValueError
        value = Decimal(raw)
        if (
            not value.is_finite()
            or value.copy_abs() > Decimal("1e18")
            or not negative
            and value < 0
            or integer
            and value != value.to_integral_value()
        ):
            raise ValueError
        return value
    except (KeyError, TypeError, ValueError, InvalidOperation):
        raise AnalyticsCollectionError("analytics_invalid_report") from None


def aggregate_reports(
    app_id: str,
    report_date: date,
    reports: dict[str, list[dict[str, str]]],
    *,
    pending: tuple[str, ...] = (),
    notes: tuple[str, ...] = (),
) -> AppleBusinessSnapshot:
    """Inputs contain one corrected version per report; no rows means unknown, not zero."""
    metrics = {key: AnalyticsValue() for key in METRIC_KEYS}
    breakdowns = {key: {} for key in ("download_territories", "proceeds_territories", "download_sources")}
    messages = list(notes)
    for source in pending:
        for key in _GROUPS.get(source, ()):
            metrics[key] = AnalyticsValue(
                status="pending", source=source, currency="USD" if key.endswith("_usd") else None
            )
    for source, rows in reports.items():
        if source not in _GROUPS:
            continue
        totals = {key: Decimal(0) for key in _GROUPS[source]}
        matching = 0
        unrecognized = False
        renewal_status_missing = False
        paid_duration_missing = False
        for row in rows:
            try:
                day = date.fromisoformat(row["Event Date" if source == EVENTS else "Date"])
                if row["App Apple Identifier"] != app_id or day != report_date:
                    continue
                matching += 1
                if source == PURCHASES:
                    sales = _number(row, "Sales in USD", negative=True)
                    proceeds = _number(row, "Proceeds in USD", negative=True)
                    count = _number(row, "Purchases", integer=True, negative=True)
                    totals["sales_usd"] += sales
                    totals["proceeds_usd"] += proceeds
                    totals["refunds_usd"] += max(-sales, Decimal(0))
                    totals["refund_count"] += max(-count, Decimal(0))
                    territory = row["Territory"]
                    breakdowns["proceeds_territories"][territory] = (
                        breakdowns["proceeds_territories"].get(territory, Decimal(0)) + proceeds
                    )
                else:
                    # Apple includes negative download adjustments in historical snapshots.
                    count = _number(row, "Counts", integer=True, negative=source == DOWNLOADS)
                    if source == DOWNLOADS:
                        kind = row["Download Type"].casefold()
                        if kind not in {
                            "first-time download",
                            "redownload",
                            "manual update",
                            "auto-update",
                            "restore",
                        }:
                            unrecognized = True
                        key = {"first-time download": "first_downloads", "redownload": "redownloads"}.get(
                            kind
                        )
                        if key:
                            totals[key] += count
                            for output, field in (
                                ("download_territories", "Territory"),
                                ("download_sources", "Source Type"),
                            ):
                                label = row[field]
                                breakdowns[output][label] = breakdowns[output].get(label, Decimal(0)) + count
                    elif source == DISCOVERY:
                        if row["Event"] not in {"Impression", "Page view", "Tap"}:
                            unrecognized = True
                        if row["Event"] == "Impression":
                            totals["impressions"] += count
                        if row["Event"] == "Page view" and row["Page Type"] == "Product page":
                            totals["page_views"] += count
                    elif source == STATE:
                        state = row["State Metric"]
                        if state not in _STATES:
                            unrecognized = True
                        if state in _ACTIVE_STATES:
                            totals["active_subscriptions"] += count
                            if count and state != "Free trials":
                                duration = subscription_duration(row.get("Subscription Duration"))
                                if duration is None:
                                    paid_duration_missing = True
                                else:
                                    totals[PAID_DURATION_KEYS[duration]] += count
                            renewal = row.get("Auto-Renew Status")
                            if renewal == "Auto-renew on":
                                totals["auto_renewing_subscriptions"] += count
                            elif renewal == "Auto-renew off":
                                totals["non_renewing_subscriptions"] += count
                            elif count:
                                renewal_status_missing = True
                        if state in _PAID_PLAN_STATES:
                            totals["paid_subscriptions"] += count
                        if state in {"Grace period", "Billing retry", "Suspended"}:
                            totals["billing_issues"] += count
                        key = {"Free trials": "free_trials", "Paid offers": "paid_offer_subscriptions"}.get(
                            state
                        )
                        if key:
                            totals[key] += count
                    elif source == EVENTS:
                        group = row["Event Grouping"].casefold()
                        if group == "paid subscription start":
                            group = "paid subscription starts"
                        if group not in _EVENT_GROUPS:
                            unrecognized = True
                        key = {
                            "paid subscription starts": "paid_starts",
                            "paid subscriptions from offers": "offer_conversions",
                            "renewals": "renewals",
                            "voluntary churn": "voluntary_churn",
                            "involuntary churn": "involuntary_churn",
                            "recoveries from billing issue": "billing_recoveries",
                        }.get(group)
                        if key:
                            totals[key] += count
                        if row["Event Sub Type"].casefold() == "free trial starts":
                            totals["trial_starts"] += count
            except (KeyError, ValueError, TypeError):
                raise AnalyticsCollectionError("analytics_invalid_report") from None
        if unrecognized:
            for key in _GROUPS[source]:
                metrics[key] = AnalyticsValue(source=source, currency="USD" if key.endswith("_usd") else None)
            messages.append(source + ": unrecognized event category; affected metrics are unavailable")
        elif matching:
            if renewal_status_missing:
                messages.append(source + ": auto-renew status is missing or unrecognized for active rows")
            for key, value in totals.items():
                if (key in _RENEWAL_KEYS and renewal_status_missing) or (
                    key in PAID_DURATION_KEYS.values() and paid_duration_missing
                ):
                    metrics[key] = AnalyticsValue(source=source)
                    continue
                metrics[key] = AnalyticsValue(
                    value=value,
                    status="available",
                    source=source,
                    currency="USD" if key.endswith("_usd") else None,
                )
        else:
            messages.append(
                source + ": no matching rows; missing or privacy-suppressed values are unavailable"
            )
    messages.extend(
        (
            "UTC report date; Apple may correct recent reports",
            "USD sales and proceeds are Apple estimates; refund USD is the magnitude of negative sales",
            "refund_count is negative Purchases quantity, excluding partial refund transaction counts",
            "Unique Counts and Paying Users are not summed; official store conversion rate is unavailable",
            "page_views counts only Page view events with Page Type Product page",
            "Active subscriptions include paid plans, paid offers and free trials",
        )
    )
    return AppleBusinessSnapshot(
        app_id=app_id, report_date=report_date, metrics=metrics, breakdowns=breakdowns, notes=tuple(messages)
    )
