# @dwydev/epayment

Vue 3 收银台。项目安装 Vue、@dwydev/eui、@dwydev/ekit、lucide-vue-next，并在 EConfigProvider 内使用。样式扫描包含本包 dist 下的 JS 文件。

从包根导入 EPaymentCashier、EPaymentDialog 和 useOrderCancellation。订单、金额和有效期以服务端为准。应用通过 getPaymentOrder(orderNo) 返回含 data 的订单查询结果，组件不存储登录凭据，也不绑定服务地址。

EPaymentCashier 接收 codeUrl、orderNo、amountFen、status、channel 和 expiresAt。serverTime 与 serverTimeReceivedAt 用于校时。pollIntervalMs、pollErrorHintAfter 和 qrSize 控制查询间隔、连续错误提示和二维码尺寸。切换订单或卸载时结束旧轮询。statusChange 只用于刷新界面，发货或开通权益必须由服务端确认。

EPaymentDialog 的 open 通过 update:open 更新。关闭对话框只收起界面。需要取消订单时，在组件 setup 内调用 useOrderCancellation(api, confirm)，由应用提供查单、关单和二次确认。收到未确定结果时不要把订单标成已取消。

二维码在本地绘制。不要将付款码或订单响应写入路由、埋点和日志。
