import { onScopeDispose } from 'vue'
import { useMessage } from '@dwydev/eui'
import { isApiBusinessError } from '@dwydev/ekit'
import type { PaymentOrderApi, PaymentOrderView } from '../model/types'

/** 复用确认、关单与竞态反馈；确认器由宿主提供，以适配页面或嵌套弹窗。调用方需互斥操作。 */
export function useOrderCancellation(api: PaymentOrderApi, confirm: (message: string, title: string) => Promise<'confirm' | 'cancel'>) {
  const message = useMessage()
  let active = true
  onScopeDispose(() => { active = false })

  /** undefined 表示放弃确认；null 表示结果未确认；对象始终是服务端实际结果。 */
  return async (orderNo: string): Promise<PaymentOrderView | null | undefined> => {
    if (await confirm('取消后付款码失效，之后需重新下单。', '取消订单') !== 'confirm' || !active) return
    try {
      let order: PaymentOrderView
      try {
        order = (await api.closePaymentOrder(orderNo)).data
      } catch (error) {
        if (!active) return
        if (!isApiBusinessError(error) || error.businessCode !== 'PAYMENT_NOT_PENDING') throw error
        order = (await api.getPaymentOrder(orderNo)).data
      }
      if (!active) return
      if (order.status === 'failed') message.success('订单已取消')
      else if (order.status === 'success') message.success('订单已支付，无需取消')
      else message.warning('取消结果未确认，请刷新订单核对状态')
      return order
    } catch {
      if (!active) return
      message.error('取消结果未确认，请刷新订单核对状态')
      return null
    }
  }
}
