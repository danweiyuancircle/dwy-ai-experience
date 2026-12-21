"""经营报表按统计周期选择默认发送者名称和头像。"""

from dwyeapi.notify import NotificationAppearance

from .._assets import ASSET_BASE_URL

DEFAULT_APPEARANCE = NotificationAppearance(username="经营报表", avatar_url=f"{ASSET_BASE_URL}/report.png")

_REPORT_ASSET_URL = (
    "https://raw.githubusercontent.com/danweiyuancircle/dwy-ai-experience/"
    "9b69cf7f6a36b56a5b8bb018af47edf3db281586/assets/notification-icons"
)
DAILY_APPEARANCE = NotificationAppearance(
    username="经营日报报表", avatar_url=f"{_REPORT_ASSET_URL}/report-daily.png",
)
COLLECTION_FAILED_APPEARANCE = NotificationAppearance(
    username="经营采集告警", avatar_url=DEFAULT_APPEARANCE.avatar_url,
)
_WEEKLY_APPEARANCE = NotificationAppearance(
    username="经营周报报表", avatar_url=f"{_REPORT_ASSET_URL}/report-weekly.png",
)
_MONTHLY_APPEARANCE = NotificationAppearance(
    username="经营月报报表", avatar_url=f"{_REPORT_ASSET_URL}/report-monthly.png",
)
REPORT_APPEARANCES = {
    "daily": DAILY_APPEARANCE,
    "weekly": _WEEKLY_APPEARANCE,
    "ratings_weekly": _WEEKLY_APPEARANCE.model_copy(update={"username": "评分周报"}),
    "revenue_weekly": _WEEKLY_APPEARANCE.model_copy(update={"username": "收入周报"}),
    "revenue_monthly": _MONTHLY_APPEARANCE,
}
