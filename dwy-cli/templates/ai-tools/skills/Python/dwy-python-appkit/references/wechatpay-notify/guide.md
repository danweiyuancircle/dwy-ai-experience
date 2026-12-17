# 微信支付事件

选择 `dwyeapi[wechatpay]`。仅做通知接入时从 `dwyeapi.notify.wechatpay` 核对 EWechatPayNotificationVerifier 和 install_wechatpay_notifications，保留原始请求体验签解密。

已有[支付模块](../payment/guide.md)接管回调时，使用已核验的 ConfirmedWechatPayResult、PaymentNotificationContext 和 wechatpay_notification_event 构造事件，不重复挂载回调。补充字段用 extra_fields，金额、币种和支付结果以已确认事实为准。支付和退款分别验证幂等与失败重放。
