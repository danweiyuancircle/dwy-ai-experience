import { onScopeDispose } from 'vue'
import { useMessage } from '../../core/index'
import { useBlueLocale } from '../../core/locale'
import { isApiBusinessError } from '../../kit'
import type { PaymentOrderApi, PaymentOrderView } from '../model/types'

/** 复用确认、关单与竞态反馈；确认器由宿主提供，以适配页面或嵌套弹窗。调用方需互斥操作。 */
export function useOrderCancellation(api: PaymentOrderApi, confirm: (message: string, title: string) => Promise<'confirm' | 'cancel'>) {
  const message = useMessage()
  const { t } = useBlueLocale()
  const unconfirmed = () => t('取消结果未确认，请刷新订单核对状态', 'Cancellation could not be confirmed. Refresh the order to check its status.')
  let active = true
  onScopeDispose(() => { active = false })

  /** undefined 表示放弃确认；null 表示结果未确认；对象始终是服务端实际结果。 */
  return async (orderNo: string): Promise<PaymentOrderView | null | undefined> => {
    if (await confirm(t('取消后付款码失效，之后需重新下单。', 'Canceling invalidates the payment code. You will need to place a new order.'), t('取消订单', 'Cancel order')) !== 'confirm' || !active) return
    try {
      let order: PaymentOrderView
      try {
        order = (await api.closePaymentOrder(orderNo)).data
      } catch (error) {
        if (!active) return
        if (!isApiBusinessError(error) || error.ecode !== 'PAYMENT_NOT_PENDING') throw error
        order = (await api.getPaymentOrder(orderNo)).data
      }
      if (!active) return
      if (order.status === 'failed') message.success(t('订单已取消', 'Order canceled'))
      else if (order.status === 'success') message.success(t('订单已支付，无需取消', 'Order already paid. No cancellation needed.'))
      else message.warning(unconfirmed())
      return order
    } catch {
      if (!active) return
      message.error(unconfirmed())
      return null
    }
  }
}
