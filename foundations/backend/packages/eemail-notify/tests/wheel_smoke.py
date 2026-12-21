"""在仓库外检查实际 wheel 的公开合同与可选供应商导入边界。"""

import importlib.metadata
import sys

from dwyeapi.notify.email import EmailNotifyConfig, EmailNotifyRuntime, ResendWebhookConfig
from dwyeapi.notify.email.providers.resend.appearance import DEFAULT_APPEARANCE

assert importlib.metadata.version("dwyeapi") == sys.argv[1]
assert EmailNotifyConfig().resend is None
assert EmailNotifyRuntime.__name__ == "EmailNotifyRuntime"
assert ResendWebhookConfig.model_fields["path"].default == "/webhooks/resend"
assert DEFAULT_APPEARANCE.username == "邮件通知"
assert DEFAULT_APPEARANCE.avatar_url == (
    "https://raw.githubusercontent.com/danweiyuancircle/dwy-ai-experience/"
    "8c86735ec6bcfeee24f101fdccbc900b9d7bc2dd/assets/notification-icons/email.png"
)
assert not any(name == "resend" or name.startswith(("appstoreserverlibrary", "dwy_webhooks"))
               for name in sys.modules)
print("Email notify wheel base imports and optional provider boundary passed.")
