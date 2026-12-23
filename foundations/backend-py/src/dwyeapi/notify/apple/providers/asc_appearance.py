"""App Store Connect 审核模块的展示预设。"""

from dwyeapi.notify import NotificationAppearance

from .._assets import ASSET_BASE_URL, STATUS_ASSET_BASE_URL

DEFAULT_APPEARANCE = NotificationAppearance(
    username="应用审核", avatar_url=f"{ASSET_BASE_URL}/review.png",
)
BUILD_APPEARANCE = DEFAULT_APPEARANCE.model_copy(update={"username": "构建状态"})

_PENDING = NotificationAppearance(username="应用审核", avatar_url=f"{STATUS_ASSET_BASE_URL}/review-pending.png")
_APPROVED = NotificationAppearance(username="应用审核", avatar_url=f"{STATUS_ASSET_BASE_URL}/review-approved.png")
REVIEW_APPEARANCES = {
    "WAITING_FOR_REVIEW": _PENDING,
    "IN_REVIEW": _PENDING,
    "PENDING_DEVELOPER_RELEASE": _APPROVED,
    "PENDING_APPLE_RELEASE": _APPROVED,
    "READY_FOR_DISTRIBUTION": _APPROVED,
    "READY_FOR_SALE": _APPROVED,
    "REJECTED": NotificationAppearance(username="应用审核", avatar_url=f"{STATUS_ASSET_BASE_URL}/review-rejected.png"),
    "METADATA_REJECTED": NotificationAppearance(
        username="应用审核", avatar_url=f"{STATUS_ASSET_BASE_URL}/review-metadata-rejected.png",
    ),
}
