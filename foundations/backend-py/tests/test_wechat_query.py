"""微信 Native 查单只允许未成交结果缺失成交证据。"""

import json
from unittest.mock import AsyncMock, patch

import pytest

from dwyeapi.payment.config import WechatPayConfig
from dwyeapi.payment.errors import PaymentChannelError, PaymentVerifyError
from dwyeapi.payment.gateways.wechat_native import EWechatNativeGateway
from dwyeapi.payment.protocols import ChannelNotify

_ORDER = "wechat-query-123456"
_BASE = {"appid": "test-app", "mchid": "test-merchant", "out_trade_no": _ORDER}
_SUCCESS = {
    **_BASE, "trade_state": "SUCCESS", "trade_type": "NATIVE", "transaction_id": "wx-test",
    "amount": {"total": 100, "currency": "CNY"},
}


async def _query(payload, code=200):
    cfg = WechatPayConfig(
        mchid="test-merchant", appid="test-app", private_key="test-key", cert_serial="test-serial",
        public_key="test-public", public_key_id="test-pub-id", apiv3_key="a" * 32,
        notify_url="https://example.test/payments/notify",
    )
    client = AsyncMock()
    client.__aenter__.return_value.query.return_value = code, json.dumps(payload)
    with patch("dwyeapi.payment.gateways.wechat_native.AsyncWeChatPay", return_value=client):
        return await EWechatNativeGateway(cfg).query(_ORDER)


@pytest.mark.parametrize("state", ["NOTPAY", "CLOSED", "USERPAYING", "REVOKED", "PAYERROR", "REFUND"])
async def test_unpaid_query_does_not_require_success_only_fields(state):
    result = await _query({**_BASE, "trade_state": state})
    assert not isinstance(result, ChannelNotify)
    assert result.order_no == _ORDER and result.trade_state == state and result.amount_fen is None


@pytest.mark.parametrize("missing", ["amount", "transaction_id", "trade_type"])
async def test_paid_query_requires_complete_evidence(missing):
    with pytest.raises(PaymentVerifyError):
        await _query({k: v for k, v in _SUCCESS.items() if k != missing})


@pytest.mark.parametrize("invalid", [
    {"appid": "other"}, {"mchid": "other"}, {"out_trade_no": "another-order"},
    {"trade_state": "UNKNOWN"}, {"trade_type": "JSAPI"}, {"transaction_id": ""},
    {"amount": {"total": True}}, {"amount": {"total": 0}}, {"amount": {"total": 100, "currency": "USD"}},
    {"trade_state": "NOTPAY", "appid": "other"},
])
async def test_query_rejects_mismatched_or_invalid_fields(invalid):
    with pytest.raises(PaymentVerifyError):
        await _query({**_SUCCESS, **invalid})


async def test_success_query_limits_stored_fields():
    result = await _query({**_SUCCESS, "payer": {"openid": "private"}})
    assert isinstance(result, ChannelNotify)
    assert result.transaction_id == "wx-test" and result.amount_fen == 100 and result.event_type == "QUERY"
    assert "private" not in result.raw


async def test_rejected_query_cannot_create_payment_evidence():
    with pytest.raises(PaymentChannelError):
        await _query(_SUCCESS, 202)
