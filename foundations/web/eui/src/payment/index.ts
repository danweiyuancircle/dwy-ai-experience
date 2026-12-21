/**
 * @dwydev/eui/payment 包入口。
 * 收银台不发起业务下单。宿主拿到 code_url 后把本组件放进对话框或页面。
 */
export { default as EPaymentCashier } from './components/EPaymentCashier.vue'
export { default as EPaymentDialog } from './components/EPaymentDialog.vue'
export { useOrderCancellation } from './composables/useOrderCancellation'
/** 白色微信支付标识，展示时需搭配品牌绿色背景。 */
import logo from './assets/wechat-pay.svg'
export const wechatPayLogo: string = logo
export {
  PAYMENT_POLL_INTERVAL_MS,
  PAYMENT_STATUS_FAILED,
  PAYMENT_STATUS_PENDING,
  PAYMENT_STATUS_REFUND,
  PAYMENT_STATUS_SUCCESS,
  isPaymentOrderNo,
  isPaymentExpired,
  formatPaymentRemainingTime,
  parsePaymentTime,
  isTerminalPaymentStatus,
  paymentChannelLabel,
  paymentStatusClass,
  paymentStatusLabel,
} from './model/constants'
export type { PaymentOrderApi, PaymentCashierProps, PaymentOrderPage, PaymentOrderView } from './model/types'
