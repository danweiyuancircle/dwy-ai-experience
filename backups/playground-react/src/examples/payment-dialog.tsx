import { useState } from 'react'
import { EButton } from '@dwydev/eui-react'
import { EPaymentDialog, type PaymentOrderView } from '@dwydev/eui-react/payment'

const order: PaymentOrderView = {
  order_no: 'PREVIEW01', user_id: 'preview', amount_fen: 12000,
  status: 'failed', channel: 'wechat', channel_trade_no: null, code_url: null,
  description: '版画样例 · 未支付', created_at: '2026-01-01T00:00:00Z', expires_at: null
}
async function offline(): Promise<never> {
  throw new Error('演示未连接支付服务')
}

export default function EPaymentDemo() {
  const [open, setOpen] = useState(false)
  return <div className="grid gap-5">
    <EButton variant="outline" onClick={() => setOpen(true)}>查看失败订单样例</EButton>
    <EPaymentDialog open={open} onOpenChange={setOpen} order={order}
      api={{getPaymentOrder:offline, closePaymentOrder:offline}}
      renderCode={() => '演示未连接支付服务'} />
  </div>
}
