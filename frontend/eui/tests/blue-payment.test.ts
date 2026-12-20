import { mount, flushPromises } from '@vue/test-utils'
import { it, expect, vi } from 'vitest'
import { h } from 'vue'
import { EConfigProvider } from '../src/blue'
import { EPaymentCashier, EPaymentDialog, paymentChannelLabel, paymentStatusLabel } from '../src/blue/payment'

it('静态支付标签默认中文，显式语言支持英文且保留自定义渠道', () => {
  expect(paymentStatusLabel('pending')).toBe('待支付')
  expect(paymentStatusLabel('pending', 'en')).toBe('Pending payment')
  expect(paymentChannelLabel('alipay', 'en-GB')).toBe('Alipay')
  expect(paymentChannelLabel('custom', 'en-US')).toBe('custom')
})

const pending = { orderNo:'a1b2c3d4e5f64789a0b1c2d3e4f56789', codeUrl:'weixin://wxpay/bizpayurl?pr=example', amountFen:7920, channel:'wechat', status:'pending', expiresAt:'2099-10-03T00:30:00+08:00' }

it('切换语言更新渠道和支付状态，不重新请求已完成的订单', async () => {
  const getPaymentOrder = vi.fn()
  const page = mount(EConfigProvider, {
    slots: { default: () => h(EPaymentCashier, { ...pending, status: 'success', getPaymentOrder }) },
  })
  expect(page.text()).toContain('支付成功')
  await page.setProps({ locale: 'en-US' })
  expect(page.text()).toContain('Payment successful')
  expect(page.get('img').attributes('alt')).toBe('WeChat Pay')
  expect(page.text()).toContain(pending.orderNo)
  expect(getPaymentOrder).not.toHaveBeenCalled()
  page.unmount()
})

it('收银台本地绘码，服务端确认支付后立即移除付款码', async () => {
  const getPaymentOrder = vi.fn().mockResolvedValue({data:{status:'success'}})
  const page = mount(EPaymentCashier,{props:{...pending,getPaymentOrder}})
  expect(page.find('.payment-qr svg').exists()).toBe(true)
  expect(page.text()).toContain('¥79.20')
  expect(page.text()).not.toContain(pending.codeUrl)
  await flushPromises()
  expect(page.emitted('statusChange')).toEqual([['success']])
  expect(page.find('.payment-qr').exists()).toBe(false)
  page.unmount()
})

it('截止时间不合法时隐藏二维码，等待服务端确认订单', async () => {
  const getPaymentOrder = vi.fn().mockResolvedValue({data:{status:'pending'}})
  const page = mount(EPaymentCashier,{props:{...pending,getPaymentOrder,expiresAt:'invalid'}})
  await flushPromises()
  expect(page.text()).toContain('支付截止时间无效')
  expect(page.find('.payment-qr').exists()).toBe(false)
  expect(page.emitted('statusChange')).toBeUndefined()
  page.unmount()
})

it('关闭收银台只通知宿主，不改动订单状态', async () => {
  const page = mount(EPaymentDialog,{props:{open:true,title:'支付'},attachTo:document.body})
  await flushPromises()
  document.querySelector<HTMLButtonElement>('[aria-label="关闭支付窗口"]')!.click()
  expect(page.emitted('update:open')).toEqual([[false]])
  expect(page.emitted('statusChange')).toBeUndefined()
  page.unmount()
})
