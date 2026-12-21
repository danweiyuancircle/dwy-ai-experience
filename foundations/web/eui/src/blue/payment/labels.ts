import { paymentChannelLabel as channelZh, paymentStatusLabel as statusZh } from '../../payment/model/constants'

/** 静态调用传入当前语言，省略时使用中文。 */
export function paymentStatusLabel(status: string, locale = 'zh-CN'): string {
  if (!/^en(?:-|$)/i.test(locale)) return statusZh(status)
  switch (status) {
    case 'pending': return 'Pending payment'
    case 'success': return 'Payment successful'
    case 'failed': return 'Payment canceled'
    case 'refund': return 'Refund submitted'
    default: return 'Unknown status'
  }
}

/** 按传入语言显示支付渠道，未知渠道保留原值。 */
export function paymentChannelLabel(channel: string, locale = 'zh-CN'): string {
  if (!/^en(?:-|$)/i.test(locale)) return channelZh(channel)
  if (channel === 'wechat') return 'WeChat'
  if (channel === 'alipay') return 'Alipay'
  return channel
}
