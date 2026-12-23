"""仅按已验签事件与交易事实分类；价格不是状态通知产生收入的证据。"""

from dwyeapi.notify import NotificationAppearance

from .._assets import ASSET_BASE_URL, STATUS_ASSET_BASE_URL
from ..appearance import app_appearance
from .apple_models import VerifiedAppleNotification

DEFAULT_APPEARANCE = NotificationAppearance(username="购买通知", avatar_url=f"{ASSET_BASE_URL}/purchase.png")

SUBSCRIPTION_APPEARANCE = NotificationAppearance(
    username="订阅购买", avatar_url=f"{ASSET_BASE_URL}/subscription.png",
)
RENEWAL_APPEARANCE = NotificationAppearance(
    username="订阅续订",
    avatar_url=(
        "https://raw.githubusercontent.com/danweiyuancircle/dwy-ai-experience/"
        "d6c1b5145ee0a3a13e0a919463d56a0a1469100d/assets/notification-icons/renewal.png"
    ),
)
BUYOUT_APPEARANCE = NotificationAppearance(username="买断购买", avatar_url=f"{ASSET_BASE_URL}/purchase.png")
REFUND_APPEARANCE = NotificationAppearance(
    username="退款通知", avatar_url=f"{ASSET_BASE_URL}/refund.png",
)
_REFUNDS = {
    "REFUND": REFUND_APPEARANCE,
    "CONSUMPTION_REQUEST": NotificationAppearance(
        username="退款申请", avatar_url=f"{STATUS_ASSET_BASE_URL}/refund-request.png",
    ),
    "REFUND_DECLINED": NotificationAppearance(
        username="退款被拒", avatar_url=f"{STATUS_ASSET_BASE_URL}/refund-declined.png",
    ),
    "REFUND_REVERSED": NotificationAppearance(
        username="退款撤销", avatar_url=f"{STATUS_ASSET_BASE_URL}/refund-reversed.png",
    ),
}
ACTIVITY_APPEARANCE = NotificationAppearance(username="内购动态", avatar_url=f"{ASSET_BASE_URL}/general.png")


def apple_notification_appearance(
    notice: VerifiedAppleNotification, *, app_name: str | None = None,
) -> NotificationAppearance:
    """返回逐事件默认展示，可指定应用名称；显式通知器展示仍优先。"""
    appearance = _event_appearance(notice)
    return appearance if app_name is None else app_appearance(appearance, app_name)


def _event_appearance(notice: VerifiedAppleNotification) -> NotificationAppearance:
    if notice.environment != "Production":
        return ACTIVITY_APPEARANCE
    if notice.notification_type in _REFUNDS:
        return _REFUNDS[notice.notification_type]
    tx = notice.transaction_details
    if (tx is None or tx.ownership_type != "PURCHASED" or tx.price_milliunits is None
            or tx.price_milliunits == 0 or tx.currency is None or tx.transaction_id is None
            or tx.purchase_date is None or tx.revocation_date is not None):
        return ACTIVITY_APPEARANCE
    event = (notice.notification_type, notice.subtype)
    if tx.product_type == "Auto-Renewable Subscription" and event in {
        ("DID_RENEW", None), ("DID_RENEW", "BILLING_RECOVERY"),
    }:
        return RENEWAL_APPEARANCE
    if tx.product_type == "Auto-Renewable Subscription" and event in {
        ("SUBSCRIBED", "INITIAL_BUY"), ("SUBSCRIBED", "RESUBSCRIBE"),
        ("DID_CHANGE_RENEWAL_PREF", "UPGRADE"), ("OFFER_REDEEMED", "UPGRADE"),
    }:
        return SUBSCRIPTION_APPEARANCE
    if tx.product_type == "Non-Consumable" and event == ("ONE_TIME_CHARGE", None):
        return BUYOUT_APPEARANCE
    return ACTIVITY_APPEARANCE
