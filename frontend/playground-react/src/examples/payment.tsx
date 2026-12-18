import { EPaymentStatus } from '@dwydev/eui-react/payment'

export default function EPaymentStatusDemo() {
  return <div className="flex flex-wrap gap-3">
      {['pending','success','failed','refund'].map(status =>
        <EPaymentStatus key={status} status={status}/>)}
    </div>
}
