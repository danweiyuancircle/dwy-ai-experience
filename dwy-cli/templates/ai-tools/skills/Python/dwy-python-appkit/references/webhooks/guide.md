# Webhook 按来源接入

通用投递使用[通知模块](../notify/guide.md)。接收事件按来源选择 [Apple](../apple-notify/guide.md)、[邮件](../email-notify/guide.md) 或[微信支付](../wechatpay-notify/guide.md)。依赖均由同一个 dwyeapi 版本提供。

保存验签所需的原始请求体和头部，核对来源配置、签名、事件标识和重放处理。未通过验签不得执行副作用。明确持久化、应答和异步投递的顺序，按来源协议处理失败。不要记录原始敏感载荷。
