/**
 * 收银台：本地二维码、金额与订单号、终态停止轮询。
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils'
import EPaymentCashier from '../../src/payment/components/EPaymentCashier.vue'
import { PAYMENT_POLL_INTERVAL_MS } from '../../src/payment/model/constants'

const ORDER_NO = 'a1b2c3d4e5f64789a0b1c2d3e4f56789'
const CODE_URL = 'weixin://wxpay/bizpayurl?pr=abc123'

const getPaymentOrder = vi.hoisted(() => vi.fn())


enableAutoUnmount(afterEach)

function order(status: string) {
  return {
    data: {
      order_no: ORDER_NO,
      user_id: '1001',
      amount_fen: 7920,
      status,
      channel: 'wechat',
      channel_trade_no: null,
      code_url: CODE_URL,
      description: '收银台',
      created_at: '2026-10-03T00:00:00',
      expires_at: '2099-10-03T00:30:00+08:00',
    },
    status: 200,
    statusText: 'OK',
    headers: {},
    config: {},
  }
}

function mountCashier(props: Record<string, unknown> = {}) {
  return mount(EPaymentCashier, {
    props: {
      getPaymentOrder,
      codeUrl: CODE_URL,
      orderNo: ORDER_NO,
      amountFen: 7920,
      status: 'pending',
      channel: 'wechat',
      expiresAt: '2099-10-03T00:30:00+08:00',
      pollIntervalMs: PAYMENT_POLL_INTERVAL_MS,
      ...props,
    },
  })
}

describe('EPaymentCashier', () => {
  beforeEach(() => {
    getPaymentOrder.mockReset()
    getPaymentOrder.mockResolvedValue(order('pending'))
    vi.useFakeTimers()
    vi.setSystemTime(new Date('2026-11-05T00:00:00Z'))
  })

  afterEach(() => {
    vi.useRealTimers()
  })

  it('待支付时在本地画出二维码并展示金额和订单号', async () => {
    const wrapper = mountCashier()
    await flushPromises()

    expect(wrapper.find('.payment-qr svg').exists()).toBe(true)
    expect(wrapper.find('.payment-qr img').exists()).toBe(false)
    expect(wrapper.find('img[alt="微信支付"]').exists()).toBe(true)
    expect(wrapper.text()).not.toContain('复制订单号')
    expect(wrapper.text()).toContain('¥79.20')
    expect(wrapper.text()).toContain(ORDER_NO)
    expect(wrapper.text()).toContain('待支付')
    expect(wrapper.text()).not.toContain(CODE_URL)
    expect(wrapper.html()).not.toContain('api.qrserver.com')
    expect(getPaymentOrder).toHaveBeenCalledWith(ORDER_NO)
    expect(wrapper.text()).toContain('支付截止')
    expect(wrapper.text()).not.toContain('两小时')
  })

  it('支付截止后隐藏二维码，继续向服务端核对而不伪造已关闭', async () => {
    vi.setSystemTime(new Date('2026-11-04T00:00:00Z'))
    const wrapper = mountCashier({ expiresAt: '2026-11-04T08:00:01+08:00' })
    await flushPromises()
    expect(wrapper.find('.payment-qr').exists()).toBe(true)
    await vi.advanceTimersByTimeAsync(PAYMENT_POLL_INTERVAL_MS)
    await flushPromises()

    expect(wrapper.find('.payment-qr').exists()).toBe(false)
    expect(wrapper.text()).toContain('支付时限已到')
    expect(wrapper.attributes('data-status')).toBe('pending')
    expect(wrapper.emitted('statusChange')).toBeUndefined()
    expect(getPaymentOrder).toHaveBeenCalledTimes(2)
  })

  it('每秒按实际截止时间显示剩余时间，不增加支付查询频率', async () => {
    const wrapper = mountCashier({ expiresAt: '2026-11-05T08:30:00+08:00' })
    await flushPromises()
    expect(wrapper.text()).toContain('剩余支付时间 30:00')

    await vi.advanceTimersByTimeAsync(1000)
    expect(wrapper.text()).toContain('剩余支付时间 29:59')
    expect(getPaymentOrder).toHaveBeenCalledTimes(1)

    vi.setSystemTime(new Date('2026-11-05T00:10:00Z'))
    await vi.advanceTimersByTimeAsync(1000)
    expect(wrapper.text()).toContain('剩余支付时间 19:59')
    expect(getPaymentOrder).toHaveBeenCalledTimes(2)
  })

  it('设备时钟偏慢时按服务端时间显示并判断截止', async () => {
    vi.setSystemTime(new Date('2026-11-04T23:59:58Z'))
    const wrapper = mountCashier({
      expiresAt: '2026-11-05T08:30:00+08:00',
      serverTime: '2026-11-05T08:00:00+08:00',
    })
    await flushPromises()
    expect(wrapper.text()).toContain('剩余支付时间 30:00')

    await vi.advanceTimersByTimeAsync(1800000)
    expect(wrapper.find('.payment-qr').exists()).toBe(false)
    expect(wrapper.text()).toContain('支付时限已到')
  })

  it('打开收银台前经过的时间计入倒计时', async () => {
    const receivedAt = performance.now()
    await vi.advanceTimersByTimeAsync(5000)
    const wrapper = mountCashier({
      expiresAt: '2026-11-05T08:30:00+08:00',
      serverTime: '2026-11-05T08:00:00+08:00',
      serverTimeReceivedAt: receivedAt,
    })
    await flushPromises()
    expect(wrapper.text()).toContain('剩余支付时间 29:55')
  })

  it('延迟和乱序响应不能延长倒计时或重新展示已过期二维码', async () => {
    let resolveFirst!: (value: ReturnType<typeof order> & { data: { server_time: string } }) => void
    let resolveThird!: (value: ReturnType<typeof order> & { data: { server_time: string } }) => void
    const response = (server_time: string) => ({ ...order('pending'), data: { ...order('pending').data, server_time } })
    getPaymentOrder
      .mockReturnValueOnce(new Promise(resolve => { resolveFirst = resolve }))
      .mockResolvedValueOnce(response('2026-11-05T00:00:02Z'))
      .mockReturnValueOnce(new Promise(resolve => { resolveThird = resolve }))
    const wrapper = mountCashier({ expiresAt: '2026-11-05T00:00:05Z', serverTime: '2026-11-05T00:00:00Z' })

    await vi.advanceTimersByTimeAsync(3000)
    expect(wrapper.text()).toContain('剩余支付时间 00:02')
    resolveFirst(response('2026-11-05T00:00:00Z'))
    await flushPromises()
    expect(wrapper.text()).toContain('剩余支付时间 00:02')

    await vi.advanceTimersByTimeAsync(2000)
    expect(wrapper.find('.payment-qr').exists()).toBe(false)
    resolveThird(response('2026-11-05T00:00:04Z'))
    await flushPromises()
    expect(wrapper.find('.payment-qr').exists()).toBe(false)
    expect(wrapper.text()).toContain('支付时限已到')
  })

  it('忽略无效服务端时间，支付截止时间无效时不展示付款码', async () => {
    getPaymentOrder.mockResolvedValue({ ...order('pending'), data: { ...order('pending').data, server_time: 'invalid' } })
    const wrapper = mountCashier({ expiresAt: '2026-11-05T00:30:00Z', serverTime: 'invalid' })
    await flushPromises()
    expect(wrapper.text()).toContain('剩余支付时间 30:00')
    expect(wrapper.text()).not.toContain('NaN')

    await wrapper.setProps({ expiresAt: 'invalid' })
    expect(wrapper.find('.payment-qr').exists()).toBe(false)
    expect(wrapper.text()).toContain('支付截止时间无效')
  })

  it('切换订单时使用新订单时钟，不沿用上一张订单的时间', async () => {
    const wrapper = mountCashier({ expiresAt: '2026-11-05T00:10:01Z', serverTime: '2026-11-05T00:10:00Z' })
    await vi.advanceTimersByTimeAsync(1000)
    expect(wrapper.find('.payment-qr').exists()).toBe(false)

    await wrapper.setProps({
      orderNo: 'b1b2c3d4e5f64789a0b1c2d3e4f56789',
      expiresAt: '2026-11-05T00:00:30Z',
      serverTime: '2026-11-05T00:00:00Z',
      serverTimeReceivedAt: performance.now(),
    })
    expect(wrapper.find('.payment-qr').exists()).toBe(true)
    expect(wrapper.text()).toContain('剩余支付时间 00:30')
  })

  it('恢复网页时立即重算倒计时，不等待轮询或积累后台计时误差', async () => {
    const wrapper = mountCashier({ expiresAt: '2026-11-05T08:30:00+08:00' })
    await flushPromises()

    vi.setSystemTime(new Date('2026-11-05T00:22:03Z'))
    document.dispatchEvent(new Event('visibilitychange'))
    await flushPromises()
    expect(wrapper.text()).toContain('剩余支付时间 07:57')
    expect(getPaymentOrder).toHaveBeenCalledTimes(1)
  })

  it('倒计时归零即撤码，等待服务端确认订单状态', async () => {
    const wrapper = mountCashier({ expiresAt: '2026-11-05T08:00:01+08:00' })
    await flushPromises()
    expect(wrapper.text()).toContain('剩余支付时间 00:01')

    await vi.advanceTimersByTimeAsync(1000)
    expect(wrapper.find('.payment-qr').exists()).toBe(false)
    expect(wrapper.text()).toContain('支付时限已到')
    expect(wrapper.text()).not.toContain('剩余支付时间')
    expect(wrapper.attributes('data-status')).toBe('pending')
    expect(wrapper.emitted('statusChange')).toBeUndefined()
    expect(getPaymentOrder).toHaveBeenCalledTimes(1)
  })

  it('超过一小时的旧订单展示时分秒，无截止时间的历史订单不显示倒计时', async () => {
    const wrapper = mountCashier({ expiresAt: '2026-11-05T09:00:01+08:00' })
    await flushPromises()
    expect(wrapper.text()).toContain('剩余支付时间 01:00:01')

    await wrapper.setProps({ expiresAt: null })
    await vi.advanceTimersByTimeAsync(1000)
    expect(wrapper.text()).not.toContain('剩余支付时间')
    expect(wrapper.find('.payment-qr').exists()).toBe(true)
  })

  it('恢复支付宝旧单时不把支付标识写成微信', async () => {
    const wrapper = mountCashier({ channel: 'alipay' })
    await flushPromises()
    expect(wrapper.find('img[alt="微信支付"]').exists()).toBe(false)
    expect(wrapper.text()).toContain('支付宝')
  })

  it('轮询到成功后收起二维码并不再查询', async () => {
    getPaymentOrder
      .mockResolvedValueOnce(order('pending'))
      .mockResolvedValueOnce(order('success'))
    const wrapper = mountCashier()
    await flushPromises()

    await vi.advanceTimersByTimeAsync(PAYMENT_POLL_INTERVAL_MS)
    await flushPromises()

    expect(wrapper.text()).toContain('支付成功')
    expect(wrapper.find('.payment-qr').exists()).toBe(false)
    expect(wrapper.text()).not.toContain('剩余支付时间')
    expect(vi.getTimerCount()).toBe(0)
    expect(wrapper.emitted('statusChange')?.[0]).toEqual(['success'])
    const callsAfterSuccess = getPaymentOrder.mock.calls.length

    await vi.advanceTimersByTimeAsync(PAYMENT_POLL_INTERVAL_MS * 3)
    await flushPromises()
    expect(getPaymentOrder.mock.calls.length).toBe(callsAfterSuccess)
  })

  it('迟到的待支付响应不能覆盖已经确认的支付成功', async () => {
    let resolveOld!: (value: ReturnType<typeof order>) => void
    getPaymentOrder
      .mockReturnValueOnce(new Promise<ReturnType<typeof order>>(resolve => { resolveOld = resolve }))
      .mockResolvedValueOnce(order('success'))
    const wrapper = mountCashier()
    await vi.advanceTimersByTimeAsync(PAYMENT_POLL_INTERVAL_MS)
    await flushPromises()
    expect(wrapper.attributes('data-status')).toBe('success')
    resolveOld(order('pending'))
    await flushPromises()
    expect(wrapper.attributes('data-status')).toBe('success')
    expect(wrapper.find('.payment-qr').exists()).toBe(false)
    expect(wrapper.emitted('statusChange')).toEqual([['success']])
  })

  it('一开始就是成功时不画码也不查询', async () => {
    const wrapper = mountCashier({ status: 'success', codeUrl: CODE_URL })
    await flushPromises()

    expect(wrapper.text()).toContain('支付成功')
    expect(wrapper.find('.payment-qr').exists()).toBe(false)
    expect(getPaymentOrder).not.toHaveBeenCalled()
  })

  it('订单号不合法时不发请求', async () => {
    const wrapper = mountCashier({ orderNo: 'bad' })
    await flushPromises()

    expect(wrapper.text()).toContain('订单号无效')
    expect(getPaymentOrder).not.toHaveBeenCalled()
  })

  it('没有二维码内容时不画码，待支付仍会查询', async () => {
    const wrapper = mountCashier({ codeUrl: null })
    await flushPromises()

    expect(wrapper.text()).toContain('暂无付款二维码')
    expect(wrapper.find('.payment-qr').exists()).toBe(false)
    expect(getPaymentOrder).toHaveBeenCalledTimes(1)
  })

  it('连续查询失败后提示，并继续留给用户扫码', async () => {
    getPaymentOrder.mockRejectedValue(new Error('network'))
    const wrapper = mountCashier()
    await flushPromises()
    await vi.advanceTimersByTimeAsync(PAYMENT_POLL_INTERVAL_MS)
    await flushPromises()
    await vi.advanceTimersByTimeAsync(PAYMENT_POLL_INTERVAL_MS)
    await flushPromises()

    expect(wrapper.text()).toContain('暂时查不到支付结果')
    expect(wrapper.find('.payment-qr svg').exists()).toBe(true)
  })

  it('卸载后停止轮询', async () => {
    const wrapper = mountCashier()
    await flushPromises()
    wrapper.unmount()
    await vi.advanceTimersByTimeAsync(PAYMENT_POLL_INTERVAL_MS * 3)
    await flushPromises()

    expect(getPaymentOrder).toHaveBeenCalledTimes(1)
  })

  it('卸载后清理倒计时和页面恢复监听', async () => {
    const removeListener = vi.spyOn(document, 'removeEventListener')
    const wrapper = mountCashier({ expiresAt: '2026-11-05T08:30:00+08:00' })
    await flushPromises()
    expect(vi.getTimerCount()).toBe(2)
    wrapper.unmount()

    expect(vi.getTimerCount()).toBe(0)
    expect(removeListener).toHaveBeenCalledWith('visibilitychange', expect.any(Function), undefined)
    removeListener.mockRestore()
  })
})
