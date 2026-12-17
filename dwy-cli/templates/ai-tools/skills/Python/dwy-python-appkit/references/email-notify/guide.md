# 邮件事件

选择 `dwyeapi[email-notify]`，从 `dwyeapi.notify.email` 引入 EmailNotifyConfig、ResendWebhookConfig 和 install_email_notifications。宿主配置接收路径、验签密钥和通知目标，核对重复投递、签名失败与不支持的事件。不要把邮件正文、收件地址和凭据直接转发到通知渠道。发送验证码见[发信](../eapi/mail.md)。
