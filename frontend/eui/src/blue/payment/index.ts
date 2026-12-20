/** 收银台只展示并核对已创建的订单。 */
export { default as EPaymentCashier } from './EPaymentCashier.vue'
export { default as EPaymentDialog } from './EPaymentDialog.vue'
export { useOrderCancellation } from './useOrderCancellation'
export { paymentChannelLabel, paymentStatusLabel } from './labels'
export { default as wechatPayLogo } from '../../payment/assets/wechat-pay.svg'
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
  paymentStatusClass,
} from '../../payment/model/constants'
export type * from '../../payment/model/types'
