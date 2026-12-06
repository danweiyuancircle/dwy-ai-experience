"""Apple 通知公开入口；验签、白名单事实和可注入品牌的 Discord 文案独立于业务项目。"""

from .providers.app_transaction import apple_original_platform
from .providers.apple import EAppleNotificationVerifier
from .providers.apple_appearance import apple_notification_appearance
from .providers.apple_content import apple_notification_content
from .providers.apple_models import (
    AppleRenewalDetails,
    AppleTransactionDetails,
    RefundRequestReason,
    VerifiedAppleNotification,
    apple_refund_request_reason,
    apple_renewal_details,
    apple_transaction_details,
)

__all__ = [
    "EAppleNotificationVerifier", "AppleRenewalDetails", "AppleTransactionDetails", "RefundRequestReason",
    "VerifiedAppleNotification", "apple_notification_content", "apple_notification_appearance",
    "apple_refund_request_reason",
    "apple_renewal_details", "apple_transaction_details", "apple_original_platform",
]
