import { useState } from 'react'
import { EToggleGroup } from '@dwydev/eui-react'
import { EPaymentCashier, type PaymentOrderView } from '@dwydev/eui-react/payment'

export default function EPaymentDemo() {
  const [status, setStatus] = useState('pending')
  const [start, setStart] = useState(Date.now)
  const order: PaymentOrderView = {
    order_no:'PREVIEW01', user_id:'preview', amount_fen:12000,
    status, channel:'wechat', channel_trade_no:null, code_url:'EUI React demo only',
    description:'限量版画 · 海岸', created_at:new Date(start).toISOString(),
    expires_at:new Date(start + 600000).toISOString(),
  }
  return <div className="grid w-full max-w-sm justify-items-center gap-4">
    <EToggleGroup aria-label="示例订单状态" variant="outline" value={status}
      options={[{value:'pending',label:'待支付'},{value:'failed',label:'未完成'}]}
      onChange={value=>{if(value){setStatus(value);setStart(Date.now())}}}/>
    <EPaymentCashier order={order} api={{
      getPaymentOrder:async()=>({data:order}),
      closePaymentOrder:async()=>({data:{...order,status:'failed'}}),
    }} onTerminal={next=>setStatus(next.status)}/>
    <p className="text-xs text-muted-foreground">本地演示，二维码仅含示例文字，不可付款。</p>
  </div>
}
