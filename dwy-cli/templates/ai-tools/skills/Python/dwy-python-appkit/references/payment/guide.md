# 支付和退款

0.18.1 起，微信 Native 查单可返回 `dwyeapi.payment.protocols.UnpaidQuery`，金额可空且没有成交凭证。先区分结果类型，再对成功的 ChannelNotify 核对本地价格和订单。删除业务侧未支付字段适配，保留本地关单与权益规则。

选择 `dwyeapi[payment]`，使用 `dwyeapi.payment` 的 PaymentConfig、WechatPayConfig 和 create_payment。支付宝另选 alipay，支付表迁移另选 migrations。商户配置由服务端注入，前端只消费订单结果。

- 宿主负责鉴权、商品定价、审批和权益。先持久化稳定订单意图，再请求渠道。同键同参数复用，参数冲突拒绝。结果未知时核对原单，不自动生成另一笔订单。
- 回调验签、解密并核对商户、金额、币种与订单。支付、关单和退款按渠道权威结果落库，重复通知不能重复履约。核对重复退款、退款累计金额、超时与回查。
- 支付表迁移从 `dwyeapi.payment.migrations` 核对 upgrade_payment_tables 和 downgrade_payment_tables，在宿主迁移链上追加修订，保留资金记录和历史约束。
- 通知见[微信支付事件](../wechatpay-notify/guide.md)。通知投递与资金状态分离，验证重放、失败重试及幂等。模拟、沙箱与真实交易分开报告。
