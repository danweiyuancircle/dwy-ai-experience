# 通知投递

选择 `dwyeapi[notify]`。从 `dwyeapi.notify` 引入 NotificationConfig 与 ENotifier，按应用配置目标和展示。事件结构见 `dwyeapi.notify.events.NotificationEvent`，路由与去重见 `dwyeapi.notify.relay.ENotificationRelay`。

- 逐事件设置 appearance，未指定时使用模块预设。使用 NotificationField 和 render_notification_fields 追加公开字段，按目标字节预算截断，保留必要事实。不得泄露签名、地址凭据或完整个人信息。
- 需要事务投递时，用 `dwyeapi.notify.sqlalchemy` 的 build_delivery_table 和 ESQLAlchemyDeliveryQueue。宿主迁移表、管理事务与投递进程，确保回滚不发送，重放不重复产生业务效果。
- 核对多目标部分失败、超时、重试和资源释放。进程内去重不能替代跨实例持久化。事件来源见[Webhook](../webhooks/guide.md)。
