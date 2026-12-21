import { QRCodeSVG } from 'qrcode.react'
import { useEffect, useRef, useState, type ReactNode } from 'react'
import { EBadge, EButton, ECard, ESeparator } from './controls'
import { EConfirmDialog, EDialog } from './scenes'
import { paymentChannelLabel, PAYMENT_QR_SIZE, paymentStatusLabel, isPaymentExpired, parsePaymentTime,
  isPaymentOrderNo, isTerminalPaymentStatus, PAYMENT_POLL_INTERVAL_MS, PAYMENT_POLL_ERROR_HINT_AFTER,
  formatPaymentRemainingTime } from '../../eui/src/payment/model/constants'
import type { PaymentOrderView, PaymentOrderApi } from '../../eui/src/payment/model/types'

export type { PaymentOrderView, PaymentOrderApi, PaymentOrderPage } from '../../eui/src/payment/model/types'

/** 原样采用后端返回的支付状态。 */
export function EPaymentStatus({ status }: { status: string }) {
  // failed 包含渠道失败、关闭和撤销，不能断言是用户取消。
  const variant = status === 'pending' ? 'warning' : status === 'success' ? 'success'
    : status === 'failed' ? 'error' : 'secondary'
  return <EBadge role="status" variant={variant}>{status === 'failed' ? '支付未完成' : paymentStatusLabel(status)}</EBadge>
}

/** order 为宿主取得的当前订单，默认本地生成支付码，自定义 renderCode 也不得将码内容发往第三方。 */
export interface CashierProps {
  order: PaymentOrderView
  api: PaymentOrderApi
  renderCode?: (url: string) => ReactNode
  onTerminal?: (order: PaymentOrderView) => void
}

function Cashier({ order, api, renderCode, onTerminal }: CashierProps) {
  const alive = useRef(false)
  const callbacks = useRef({ api, onTerminal })
  useEffect(() => {
    callbacks.current = { api, onTerminal }
  }, [api, onTerminal])
  useEffect(() => {
    alive.current = true
    return () => { alive.current = false }
  }, [])
  const [current, setCurrent] = useState(order)
  const [error, setError] = useState('')
  const [closing, setClosing] = useState(false)
  const [retry, setRetry] = useState(0)
  const [time, setTime] = useState(() => parsePaymentTime(order.server_time) ?? Date.now())
  const pending = current.status === 'pending'
  const expired = isPaymentExpired(current.expires_at, time)
  const valid = isPaymentOrderNo(order.order_no)
  function check(next: PaymentOrderView) {
    if (next.order_no !== order.order_no || next.user_id !== order.user_id || next.amount_fen !== order.amount_fen || next.channel !== order.channel
      || !(next.status === 'pending' || isTerminalPaymentStatus(next.status))) throw Error('订单信息不匹配')
    return next
  }
  useEffect(() => {
    if (!pending || !valid || closing) return
    let active = true
    let failures = 0
    let timer: ReturnType<typeof setTimeout>
    let base = time
    let start = performance.now()
    const clock = setInterval(() => setTime(base + performance.now() - start), 1000)
    async function poll() {
      let next: PaymentOrderView
      try {
        next = check((await callbacks.current.api.getPaymentOrder(order.order_no)).data)
      } catch {
        if (!active) return
        if (++failures >= PAYMENT_POLL_ERROR_HINT_AFTER) setError('暂时无法确认支付状态，正在重新查询')
        timer = setTimeout(poll, PAYMENT_POLL_INTERVAL_MS)
        return
      }
      if (!active) return
      failures = 0
      setCurrent(next)
      setError('')
      base = parsePaymentTime(next.server_time) ?? (base + performance.now() - start)
      start = performance.now()
      setTime(base)
      if (isTerminalPaymentStatus(next.status)) callbacks.current.onTerminal?.(next)
      else timer = setTimeout(poll, PAYMENT_POLL_INTERVAL_MS)
    }
    timer = setTimeout(poll, retry ? 0 : PAYMENT_POLL_INTERVAL_MS)
    return () => { active = false; clearTimeout(timer); clearInterval(clock) }
  }, [order.order_no, pending, valid, closing, retry])

  if (!valid) return <p role="alert">订单号无效</p>
  const remaining = formatPaymentRemainingTime(current.expires_at, time)
  return <ECard className="w-full min-w-0 max-w-sm">
    <div className="grid min-w-0 justify-items-center gap-4">
    <div className="flex w-full items-center justify-between gap-3">
      <span className="text-sm font-medium">{paymentChannelLabel(current.channel)}支付</span>
      <EPaymentStatus status={current.status}/>
    </div>
    <ESeparator/>
    <div className="grid gap-1 text-center">
      <p className="break-all text-sm text-muted-foreground">{current.description}</p>
      <strong className="text-3xl tracking-tight tabular-nums">¥{(current.amount_fen / 100).toFixed(2)}</strong>
    </div>
    {pending && <>
      {expired ? <p>付款码已过期，等待服务端确认</p> : current.code_url
        ? <div className="max-w-full rounded-xl border bg-white p-3 text-black">{renderCode ? renderCode(current.code_url) : <QRCodeSVG aria-label={paymentChannelLabel(current.channel) + "付款码"} value={current.code_url} level="M" size={PAYMENT_QR_SIZE} className="h-auto max-w-full"/>}</div> : <p>暂无付款码</p>}
      {!expired && remaining && <span className="text-sm text-muted-foreground tabular-nums">剩余支付时间 {remaining}</span>}
      <div className="flex gap-2">
        <EButton variant="outline" disabled={closing} onClick={() => setRetry(n => n + 1)}>查询状态</EButton>
        <EConfirmDialog title="关闭订单" description="确认关闭当前支付订单？" destructive
          trigger={<EButton variant="ghost" loading={closing}>关闭订单</EButton>} onConfirm={async () => {
          setClosing(true)
          let next: PaymentOrderView
          try {
            next = check((await api.closePaymentOrder(order.order_no)).data)
            if (!alive.current) return
            setCurrent(next)
            setError('')
          } catch {
            throw new Error('关闭订单失败，请刷新状态后重试')
          } finally {
            setClosing(false)
          }
          if (isTerminalPaymentStatus(next.status)) callbacks.current.onTerminal?.(next)
        }}/>
      </div>
    </>}
    {error && <p role="alert" className="text-sm text-destructive">{error}</p>}
    <ESeparator/>
    <div className="flex w-full items-center justify-between gap-3 text-xs text-muted-foreground">
      <span className="shrink-0">订单号</span><code className="break-all">{current.order_no}</code>
    </div>
    </div>
  </ECard>
}

/** 切换订单时重置轮询及倒计时，客户端不自行推断支付成功。 */
export function EPaymentCashier(props: CashierProps) {
  return <Cashier key={JSON.stringify([props.order.user_id, props.order.order_no, props.order.status, props.order.channel, props.order.amount_fen])} {...props} />
}

/** 弹窗退出仅停止查询，关闭订单需要单独确认。 */
export function EPaymentDialog({ open, onOpenChange, ...props }: CashierProps & {
  open: boolean; onOpenChange: (open: boolean) => void
}) {
  return <EDialog title="收银台" open={open} onOpenChange={onOpenChange}>
    {open && <EPaymentCashier {...props}/>}
  </EDialog>
}
