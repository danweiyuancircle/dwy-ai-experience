# 发信与邮箱规范化

0.18.1 起，发码须判断 send_code 的布尔结果。使用 verify_code 的 max_attempts 指定每次发码的尝试上限，重发成功后重置，核销由提供方原子完成。自定义提供方须适配该关键字。Resend 的 send_notice 可发送纯文本通知，其他提供方需确认支持。

发信选择 `dwyeapi[email]`，指定 Resend 可使用 `dwyeapi[email-resend]`。邮件事件接收见[邮件通知](../email-notify/guide.md)。

- 从 `dwyeapi.providers.email` 读取 EmailSettings、make_email_provider 和 register_email_provider。宿主配置 EMAIL__PROVIDER，按应用构建并注入 provider。自定义实现继承 EmailProviderBase，按实际签名接受 language 关键字参数，复用验证码存储与品牌模板。
- 宿主逐次把语言归一化为 zh 或 en，分别检查邮件主题和品牌文案。验证码、密钥和邮件正文不得进入日志。
- 使用 `dwyeapi.email` 的 canonicalize_email 统一查重与登录键。保留实际收件地址，避免对所有域名套用 Gmail 的点号和加号折叠规则。按业务要求用 is_folded_alias、is_common_email_domain 或 require_common_email_domain 校验。覆盖别名、域名白名单、验证码过期和重复使用。
