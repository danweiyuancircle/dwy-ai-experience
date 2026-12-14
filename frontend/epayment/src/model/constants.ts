/**
 * 收银台与支付模块对齐的状态和查询约束。
 * 不出现套餐、流量包等业务词。
 */
import { STATUS_TONE } from '@dwydev/eadmin/status/tone'
import { now } from '@dwydev/ekit'

/** 只使用可解析的服务端时间；缺失或无效时由调用方使用本地时钟。 */
export function parsePaymentTime(value: string | undefined): number | null {
  if (typeof value !== 'string') return null
  const timestamp = Date.parse(value)
  return Number.isFinite(timestamp) ? timestamp : null
}

/** 客户端到期判断只用于停止展示付款码；是否关闭仍以服务端核对为准。 */
export function isPaymentExpired(expiresAt: string | null, timestamp: number = now()): boolean {
  if (expiresAt === null) return false
  const deadline = parsePaymentTime(expiresAt)
  return deadline === null || deadline <= timestamp
}

/** 根据原支付截止格式化剩余时长，不重新分配有效期；无有效截止时不展示倒计时。 */
export function formatPaymentRemainingTime(expiresAt: string | null, timestamp: number): string {
  const deadline = expiresAt === null ? null : parsePaymentTime(expiresAt)
  if (deadline === null) return ''
  const seconds = Math.max(0, Math.ceil((deadline - timestamp) / 1000))
  const parts = [Math.floor(seconds / 60) % 60, seconds % 60]
  if (seconds >= 3600) parts.unshift(Math.floor(seconds / 3600))
  return parts.map(part => part.toString().padStart(2, '0')).join(':')
}

/** 待支付。只有这个状态展示可扫的二维码并继续轮询。 */
export const PAYMENT_STATUS_PENDING = 'pending'
/** 渠道已确认收款。 */
export const PAYMENT_STATUS_SUCCESS = 'success'
/** 关闭、撤销或支付失败。 */
export const PAYMENT_STATUS_FAILED = 'failed'
/** 业务已提交退款，不代表渠道已确认到账。本组件只展示，不发起退款。 */
export const PAYMENT_STATUS_REFUND = 'refund'

/** 终态不再轮询，也不再把付款码留在页面上。 */
const TERMINAL_PAYMENT_STATUSES = [
  PAYMENT_STATUS_SUCCESS,
  PAYMENT_STATUS_FAILED,
  PAYMENT_STATUS_REFUND,
] as const

const PAYMENT_STATUS_LABEL: Record<string, string> = {
  [PAYMENT_STATUS_PENDING]: '待支付',
  [PAYMENT_STATUS_SUCCESS]: '支付成功',
  [PAYMENT_STATUS_FAILED]: '取消支付',
  [PAYMENT_STATUS_REFUND]: '退款已提交',
}

/**
 * 与 dwy-payment 详情路径同一字符集。
 * 不合规则不发请求，避免把任意字符串拼进查询。
 */
export const PAYMENT_ORDER_NO_PATTERN = /^[0-9A-Za-z_|\-*]{6,32}$/

/** 两次查询间隔。微信回调才是入账依据，这里只刷新页面。 */
export const PAYMENT_POLL_INTERVAL_MS = 2000

/** 连续失败达到此次数才提示，单次抖动不打断扫码。 */
export const PAYMENT_POLL_ERROR_HINT_AFTER = 3

/** 二维码边长（像素）。白底包裹，深色主题下仍可被微信识别。 */
export const PAYMENT_QR_SIZE = 220

/**
 * 状态文案。未知状态不伪装成成功。
 * @param status 支付流水状态
 */
export function paymentStatusLabel(status: string): string {
  return PAYMENT_STATUS_LABEL[status] ?? '状态未知'
}

/**
 * 支付状态对应的全局徽章色。
 * 成功是完成，失败是出错，待支付还没完成，退款单独描边。未知保持灰，不伪装成待支付。
 * @param status 支付流水状态
 */
export function paymentStatusClass(status: string): string {
  if (status === PAYMENT_STATUS_SUCCESS) return STATUS_TONE.active
  if (status === PAYMENT_STATUS_FAILED) return STATUS_TONE.error
  if (status === PAYMENT_STATUS_REFUND) return STATUS_TONE.refund
  if (status === PAYMENT_STATUS_PENDING) return STATUS_TONE.pending
  return STATUS_TONE.neutral
}

/** 已知渠道的中文名。没列入的渠道保持原值，不把没接过的渠道写成微信。 */
const PAYMENT_CHANNEL_LABEL: Record<string, string> = {
  wechat: '微信',
  alipay: '支付宝',
}

/**
 * 渠道中文名。
 * @param channel 支付渠道标识
 */
export function paymentChannelLabel(channel: string): string {
  return PAYMENT_CHANNEL_LABEL[channel] ?? channel
}

/**
 * 是否终态。终态停止轮询。
 * @param status 支付流水状态
 */
export function isTerminalPaymentStatus(status: string): boolean {
  return (TERMINAL_PAYMENT_STATUSES as readonly string[]).includes(status)
}

/**
 * 订单号是否可拿去查询。
 * @param orderNo 商户订单号
 */
export function isPaymentOrderNo(orderNo: string): boolean {
  return PAYMENT_ORDER_NO_PATTERN.test(orderNo)
}
