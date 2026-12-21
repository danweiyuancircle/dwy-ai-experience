# 支付组件验证

- foundations/web/eui/tests/payment/PaymentCashier.test.ts 验证订单展示、服务器时间校准、失效和终态停止、切单与卸载。
- foundations/web/eui/tests/payment/PaymentDialog.test.ts 验证关闭和弹窗内容，不调用支付渠道。
- foundations/web/eui/tests/payment/status.test.ts 验证已知状态和未知状态的文案及颜色。

运行 pnpm --dir foundations/web/eui test tests/payment。上述用例不代表真实渠道交易验收。
