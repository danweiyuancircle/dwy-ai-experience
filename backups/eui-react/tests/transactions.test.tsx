import { act } from 'react'
import { createRoot, type Root } from 'react-dom/client'
import { beforeEach, afterEach, expect, it, vi } from 'vitest'
import { EAccountLogin, EApiKeyPage } from '../src/auth'
import { EPaymentCashier, type PaymentOrderView } from '../src/payment'

let mount: HTMLDivElement
let root: Root
beforeEach(() => {
  vi.stubGlobal('IS_REACT_ACT_ENVIRONMENT', true)
  mount = document.body.appendChild(document.createElement('div'))
  root = createRoot(mount)
})
afterEach(() => {
  act(() => root.unmount())
  mount.remove()
  vi.useRealTimers()
  vi.unstubAllGlobals()
})

it('only sends login fields to the caller and retains input after rejection', async () => {
  const submit = vi.fn(async () => { throw Error('登录失败') })
  await act(async () => root.render(<EAccountLogin onSubmit={submit}/>))
  const form = mount.querySelector('form')!
  form.querySelector('input')!.value = 'tester@example.org'
  form.querySelector('input[type=password]')!.setAttribute('value', ' padded ')
  await act(async () => form.requestSubmit())
  expect(submit).toHaveBeenCalledWith({email:'tester@example.org', password:' padded '})
  expect(form.textContent).toContain('登录失败')
  expect(form.querySelector('input')!.value).toBe('tester@example.org')
})

it('shows masked key data without issuing a credential on mount', async () => {
  const issue = vi.fn(async () => { throw Error('禁止自动签发') })
  await act(async () => root.render(<EApiKeyPage accountId="a" info={{access_key:'example', sign_secret_masked:'***', uuid:'k',created_at:'2026-01-01',last_used_at:null}} onIssue={issue}/>))
  expect(mount.textContent).toContain('***')
  expect(issue).not.toHaveBeenCalled()
})

const order: PaymentOrderView = { order_no:'TEST01', user_id:'1', amount_fen:100, status:'pending',
  description:'样例', channel:'wechat', channel_trade_no:null, code_url:null, created_at:'2026-01-01', expires_at:null }

it.each([{order_no:'OTHER2'},{channel:'alipay'}])('拒绝不一致的付款回执 %j', async patch => {
  vi.useFakeTimers()
  const onTerminal = vi.fn()
  const api = {
    getPaymentOrder: vi.fn(async () => ({data:{...order,...patch,status:'success'}})),
    closePaymentOrder: async () => { throw Error('未授权关闭订单') },
  }
  await act(async () => root.render(<EPaymentCashier api={api} order={order} onTerminal={onTerminal} renderCode={() => null}/>))
  await act(async () => vi.advanceTimersByTimeAsync(6100).then(() => {}))
  expect(onTerminal).not.toHaveBeenCalled()
  expect(mount.textContent).toContain('暂时无法确认')
  await act(async () => root.render(null))
  await vi.advanceTimersByTimeAsync(8000)
  expect(api.getPaymentOrder).toHaveBeenCalledTimes(3)
})

it('关闭订单须经过站内确认，取消不会调用关单接口', async () => {
  const api = {
    getPaymentOrder: async () => ({ data: order }),
    closePaymentOrder: vi.fn(async () => { throw Error('不应该调用') }),
  }
  await act(async () => root.render(<EPaymentCashier api={api} order={order} renderCode={() => null}/>))
  await act(async () => Array.from(mount.querySelectorAll('button')).find(b => b.textContent === '关闭订单')!.click())
  const dialog = document.querySelector('[role="alertdialog"]')!
  expect(dialog.textContent).toContain('关闭订单')
  await act(async () => Array.from(dialog.querySelectorAll('button')).find(b => b.textContent === '取消')!.click())
  expect(api.closePaymentOrder).not.toHaveBeenCalled()
})

it('收银台显示渠道、订单号和状态徽标，终态移除付款码和关单操作', async () => {
  const api = {getPaymentOrder:vi.fn(), closePaymentOrder:vi.fn()}
  const show = (status:string) => act(async () => root.render(<EPaymentCashier api={api}
    order={{...order,status,code_url:'sample'}} renderCode={()=><span>扫码区域</span>}/>))
  await show('pending')
  expect(mount.textContent).toContain('微信支付')
  expect(mount.textContent).toContain(order.order_no)
  expect(mount.textContent).toContain('扫码区域')
  await show('failed')
  expect(mount.querySelector('[role="status"][data-slot="badge"]')?.textContent).toBe('支付未完成')
  expect(mount.textContent).not.toContain('扫码区域')
  expect(mount.querySelector('button')).toBeNull()
  expect(api.closePaymentOrder).not.toHaveBeenCalled()
})

it('未提供渲染器时待支付码仅在本地生成 SVG',async () => {
  const api = {getPaymentOrder:vi.fn(),closePaymentOrder:vi.fn()}
  await act(async () => root.render(<EPaymentCashier api={api} order={{...order,code_url:'preview'}}/>))
  expect(mount.querySelector('svg[aria-label="微信付款码"]')).toBeTruthy()
  expect(mount.querySelector('img')).toBeNull()
})
