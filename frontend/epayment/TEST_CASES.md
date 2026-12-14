# 支付组件验证

- frontend/epayment/tests/PaymentCashier.test.ts 验证订单展示、服务器时间校准、失效和终态停止、切单与卸载。
- frontend/epayment/tests/PaymentDialog.test.ts 验证关闭和弹窗内容，不调用支付渠道。
- frontend/epayment/tests/status.test.ts 验证已知状态和未知状态的文案及颜色。

运行 pnpm --dir frontend/epayment test。上述用例不代表真实渠道交易验收。
