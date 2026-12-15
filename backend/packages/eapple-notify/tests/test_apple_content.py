"""可复用 Apple 文案只消费安全事实；不依赖业务工程或自动处理权益。"""

import json
from dataclasses import replace
from datetime import UTC, datetime

import httpx
import pytest


def notification(kind="ONE_TIME_CHARGE", **changes):
    """构造其他项目的安全通知对象，复用原八字段构造方式。"""
    from dwyeapi.notify.apple.apple import VerifiedAppleNotification

    return VerifiedAppleNotification(
        notification_id="portable-notice", bundle_id="com.example.portable", environment="Sandbox",
        notification_type=kind, signed_at=datetime(2026, 10, 27, tzinfo=UTC), **changes,
    )


def test_original_app_platform_is_labeled_and_absence_preserves_existing_output():
    from dwyeapi.notify.apple.apple import apple_notification_content

    assert "首次获取 App 平台：iOS" in apple_notification_content(notification(original_platform="iOS"))
    assert "首次获取 App 平台" not in apple_notification_content(notification())
    invalid = apple_notification_content(notification(original_platform="new\nvalue"))
    assert "首次获取 App 平台：未知" in invalid


@pytest.mark.parametrize("price,currency,expected", [
    (4990, "USD", "4.99 USD"), (0, "CNY", "0 CNY"), (1, "USD", "0.001 USD"),
    (3300000, "KRW", "3300 KRW"), (4990, None, "Apple 未提供（金额或币种缺失）"),
])
def test_portable_price_is_exact_and_has_no_product_brand(price, currency, expected):
    """整毫单位只换算一次，不猜币种，不将家庭共享或交易价格写成收入。"""
    from dwyeapi.notify.apple.apple import AppleTransactionDetails, apple_notification_content

    notice = notification(transaction_details=AppleTransactionDetails(
        transaction_id="tx", product_id="portable.lifetime", price_milliunits=price, currency=currency,
        storefront="AUS", purchase_date="2026-10-27T00:00:00Z", ownership_type="FAMILY_SHARED",
    ))
    content = apple_notification_content(notice, app_name="Other Project")
    assert "Other Project · 家庭共享内购授权" in content and "ADBox" not in content
    assert f"原交易金额：{expected}（家庭共享，无新增付款）" in content
    assert "购买地区：AUS" in content
    assert "购买时间：2026-10-27T00:00:00+00:00" in content
    assert "收入" not in content and "到账" not in content


@pytest.mark.parametrize("subtype", ["INITIAL_BUY", "RESUBSCRIBE"])
@pytest.mark.parametrize("ownership", ["FAMILY_SHARED", "PURCHASED", None, "UNKNOWN"])
def test_shared_subscription_access_is_distinct_from_a_purchase(subtype, ownership):
    """首次共享和重新共享都不算新付款；仅明确的家庭共享归属改变文案。"""
    from dwyeapi.notify.apple.apple import AppleTransactionDetails, apple_notification_content

    notice = notification("SUBSCRIBED", subtype=subtype, transaction_details=AppleTransactionDetails(
        ownership_type=ownership, price_milliunits=12000, currency="CNY",
        expires_date="2026-11-30T10:08:36Z",
    ))
    content = apple_notification_content(notice, app_name="Example")
    assert f"事件：SUBSCRIBED / {subtype}" in content
    assert "有效期至：2026-11-30T10:08:36+00:00" in content
    if ownership == "FAMILY_SHARED":
        assert content.startswith("Example · 家庭成员已获得订阅共享\n")
        assert "原订阅价格：12 CNY（家庭共享，无新增付款）" in content
        assert "订阅已开始" not in content
    else:
        assert content.startswith("Example · 订阅已开始\n")
        assert "交易金额：12 CNY\n" in content
        assert "无新增付款" not in content


@pytest.mark.parametrize("kind,subtype,label", [
    ("DID_RENEW", None, "家庭共享订阅已续期"),
    ("DID_CHANGE_RENEWAL_STATUS", "AUTO_RENEW_DISABLED", "已关闭自动续订（当前有效期不受影响）"),
    ("EXPIRED", "VOLUNTARY", "订阅已到期"),
    ("REVOKE", None, "家庭共享授权已撤销"),
    ("REFUND", None, "退款成功"),
])
def test_shared_subscription_keeps_lifecycle_events(kind, subtype, label):
    """家庭共享只改写获权和续期标题，不覆盖到期、退款或撤销事实。"""
    from dwyeapi.notify.apple.apple import AppleTransactionDetails, apple_notification_content

    notice = notification(kind, subtype=subtype, transaction_details=AppleTransactionDetails(
        ownership_type="FAMILY_SHARED", price_milliunits=12000, currency="CNY",
        expires_date="2026-11-30T10:08:36Z",
    ))
    content = apple_notification_content(notice, app_name="Example")
    assert content.startswith(f"Example · {label}\n")
    assert "原订阅价格：12 CNY（家庭共享，无新增付款）" in content


@pytest.mark.parametrize("reason,expected", [
    ("UNINTENDED_PURCHASE", "误购"), ("FULFILLMENT_ISSUE", "收取或使用内购内容遇到问题"),
    ("UNSATISFIED_WITH_PURCHASE", "对购买内容不满意"), ("LEGAL", "法律原因"),
    ("OTHER", "其他原因"), (None, "Apple 未提供"), ("NEW_REASON", "未知分类（NEW_REASON）"),
])
def test_refund_application_reason_is_not_a_refund_result(reason, expected):
    """未知分类、缺失值和 OTHER 不混淆；文案不冒充用户自由文本或已完成退款。"""
    from dwyeapi.notify.apple.apple import apple_notification_content

    content = apple_notification_content(notification("CONSUMPTION_REQUEST",
                                        consumption_request_reason=reason))
    assert "用户申请退款（待 Apple 审核）" in content
    assert f"申请原因（用户选择分类）：{expected}" in content
    assert "退款成功" not in content


@pytest.mark.parametrize("reason,expected", [
    (0, "其他原因（例如误购）"), (1, "应用内实际或用户感知的问题"),
    (None, "Apple 未提供"), (99, "未知分类（99）"),
])
def test_refund_result_uses_apple_classification_and_original_price(reason, expected):
    """0 是有效分类，原交易价格不能展示成实际退款金额。"""
    from dwyeapi.notify.apple.apple import AppleTransactionDetails, apple_notification_content

    content = apple_notification_content(notification("REFUND", transaction_details=AppleTransactionDetails(
        revocation_reason=reason, price_milliunits=14990, currency="AUD",
    )))
    assert f"退款原因（Apple 分类）：{expected}" in content
    assert "原交易金额：14.99 AUD" in content and "退款金额：" not in content


def test_renewal_and_old_notice_construction_remain_portable():
    """旧八字段及安全数据白名单保持兼容；续订设置不冒充权益变化。"""
    from dwyeapi.notify.apple.apple import AppleRenewalDetails, apple_notification_content

    notice = notification("DID_CHANGE_RENEWAL_STATUS", subtype="AUTO_RENEW_DISABLED",
                          product_id="monthly", transaction_id="tx", renewal_details=AppleRenewalDetails(
                              original_transaction_id="original", auto_renew_status=0,
                              renewal_price_milliunits=1990, currency="USD", expiration_intent=2,
                              is_in_billing_retry_period=True,
                          ))
    content = apple_notification_content(notice)
    for value in ("Apple · 已关闭自动续订", "当前有效期不受影响", "自动续订：已关闭", "下期价格：1.99 USD",
                  "到期原因：扣款失败", "扣款重试：是", "商品：monthly", "交易编号：tx"):
        assert value in content
    assert set(notice.public_data()) == {
        "notification_id", "bundle_id", "environment", "notification_type", "subtype", "signed_at",
        "product_id", "transaction_id",
    }


@pytest.mark.parametrize("name", ["", "x" * 101, "line\nbreak"])
def test_direct_formatter_rejects_invalid_brand_name(name):
    """独立调用同样约束注入名称，错误不回显输入。"""
    from dwyeapi.notify.apple.apple import apple_notification_content

    with pytest.raises(ValueError, match="^Invalid Apple application name$"):
        apple_notification_content(notification(), app_name=name)


@pytest.mark.parametrize("name", ["   ", "line\nbreak", "control\x7f"])
def test_application_config_rejects_names_that_cannot_be_formatted(name):
    """错误名称应在配置时失败，不等收到有效 Apple 回调才变成 500。"""
    from dwyeapi.notify.apple.config import AppleNotificationApp

    with pytest.raises(ValueError, match="Invalid Apple application name"):
        AppleNotificationApp(name=name, bundle_id="com.example.other", environment="Sandbox",
                             root_certificates=(b"offline",))


async def test_shared_sender_receives_portable_content_and_username_override(capture_notification_http):
    """真实 Discord HTTP JSON 可独立使用，既不导入 App Cloud，也不需要其数据库。"""
    from dwyeapi.notify import ENotifier, NotificationAppearance, NotificationConfig

    from dwyeapi.notify.apple.apple import apple_notification_content

    requests = []

    def receive(request):
        """离线捕获 SDK 构造的请求。"""
        requests.append(json.loads(request.content))
        return httpx.Response(200, json={"id": "123456789"})

    capture_notification_http(receive)
    content = apple_notification_content(notification("CONSUMPTION_REQUEST",
                                        consumption_request_reason="UNINTENDED_PURCHASE"), app_name="Example")
    notifier = ENotifier(NotificationConfig(
        targets={"team": "https://discord.com/api/webhooks/123456789/test-token"},
        appearance=NotificationAppearance(username="Team Apple"),
    ))
    assert (await notifier.send(content)).success
    assert requests[0]["username"] == "Team Apple"
    assert "Example · 用户申请退款" in requests[0]["content"]
    assert "误购" in requests[0]["content"]
    assert requests[0]["allowed_mentions"] == {"parse": []}


def test_content_respects_utf16_limit_and_keeps_reason():
    """业务无关长标识也必须符合 Discord 的消息限制。"""
    from dwyeapi.notify.apple.apple import (
        AppleRenewalDetails,
        AppleTransactionDetails,
        apple_notification_content,
    )

    notice = notification("CONSUMPTION_REQUEST", consumption_request_reason="UNINTENDED_PURCHASE",
                          subtype="😀" * 100, product_id="😀" * 255, transaction_id="😀" * 128,
                          transaction_details=AppleTransactionDetails(product_id="😀" * 255,
                                                                      transaction_id="😀" * 128))
    notice = replace(notice, notification_id="😀" * 128, renewal_details=AppleRenewalDetails(
        original_transaction_id="original", auto_renew_product_id="😀" * 255,
    ))
    content = apple_notification_content(notice, app_name="😀" * 100)
    assert len(content.encode("utf-16-le")) // 2 <= 2000
    assert "申请原因（用户选择分类）：误购" in content
