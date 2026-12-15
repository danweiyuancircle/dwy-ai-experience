"""App Store Connect 审核模块的展示预设。"""

from dwyeapi.notify import NotificationAppearance

from .._assets import ASSET_BASE_URL

DEFAULT_APPEARANCE = NotificationAppearance(
    username="应用审核", avatar_url=f"{ASSET_BASE_URL}/review.png",
)
BUILD_APPEARANCE = DEFAULT_APPEARANCE.model_copy(update={"username": "构建状态"})
