"""在独立已安装 wheel 环境执行，不加载宿主支付模块。"""

import sys

from dwyeapi.notify.wechatpay import ConfirmedWechatPayResult, wechatpay_notification_event

from importlib.metadata import version
assert "dwyeapi.payment" not in sys.modules
assert version("dwyeapi") == sys.argv[1]
result = ConfirmedWechatPayResult(
    event_type="TRANSACTION.SUCCESS",
    order_no="order123",
    transaction_id="wx123",
    amount_fen=1,
    trade_type="NATIVE",
    trade_state="SUCCESS",
)
event = wechatpay_notification_event(result, scope="wheel-smoke")
assert event.source == "wechatpay"
assert event.event_id == "wechat:payment:order123:success"
assert "provider_event_id" not in event.data
assert "0.01" in event.content
assert len(event.content.encode()) <= 1800
print("dwyeapi wechatpay installed wheel smoke passed")
