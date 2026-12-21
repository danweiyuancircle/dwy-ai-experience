"""微信支付通知验签与事件适配，不加载宿主支付模块。"""

from .events import wechatpay_notification_event
from .models import (
    ConfirmedWechatPayResult,
    PaymentNotificationContext,
    VerifiedPaymentNotification,
    VerifiedRefundNotification,
    WechatPayNotifyConfig,
)
from .verifier import EWechatPayNotificationVerifier, WechatPayVerificationError

__all__ = [
    "ConfirmedWechatPayResult",
    "PaymentNotificationContext",
    "VerifiedPaymentNotification",
    "VerifiedRefundNotification",
    "EWechatPayNotificationVerifier",
    "WechatPayNotifyConfig",
    "WechatPayVerificationError",
    "install_wechatpay_notifications",
    "wechatpay_notification_event",
]


def install_wechatpay_notifications(app, config: WechatPayNotifyConfig, *, verifier, sink) -> None:
    """安装可选 FastAPI 路由；调用前安装 [wechatpay] extra 并显式提供持久 sink。"""
    from .fastapi import install_wechatpay_notifications as install

    install(app, config, verifier=verifier, sink=sink)
