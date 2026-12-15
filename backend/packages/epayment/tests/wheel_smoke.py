"""由发布流程在仓库外干净环境运行，只验真实已安装wheel。"""

import importlib.util
import sys
from importlib.metadata import version

import dwyeapi.payment
from dwyeapi.payment import ENoOpPaymentHook, PaymentConfig
from dwyeapi.payment.events import PaymentEvent
from dwyeapi.payment.gateways.wechat_native import EWechatNativeGateway
from dwyeapi.payment.models import PaymentOrder
from dwyeapi.payment.refunds.models import RefundRecord

assert version("dwyeapi") == sys.argv[1]
assert importlib.util.find_spec("dwy_shared") is None
assert "dwyeapi.auth" not in sys.modules
assert importlib.util.find_spec("app") is None
assert importlib.util.find_spec("quant_billing") is None
assert importlib.util.find_spec("alipay") is None
assert not hasattr(dwyeapi.payment, "register")
assert PaymentOrder.metadata is RefundRecord.metadata is PaymentEvent.metadata
assert ENoOpPaymentHook() is not None
assert not EWechatNativeGateway(PaymentConfig().wechat).is_configured()
print("dwyeapi payment installed core wheel: OK")
