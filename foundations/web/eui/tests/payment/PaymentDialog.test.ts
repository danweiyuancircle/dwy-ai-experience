import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils'
import EPaymentDialog from '../../src/payment/components/EPaymentDialog.vue'


enableAutoUnmount(afterEach)
beforeEach(() => vi.clearAllMocks())

describe('EPaymentDialog', () => {
  it('关闭按钮只请求收起界面，不查单、不关单、不询问取消订单', async () => {
    const wrapper = mount(EPaymentDialog, {
      attachTo: document.body,
      props: { open: true, title: '订单支付' },
      slots: { default: '<div class="cashier-test">付款码</div>' },
    })
    await flushPromises()
    document.querySelector<HTMLButtonElement>('[aria-label="关闭支付窗口"]')!.click()
    await flushPromises()
    expect(wrapper.emitted('update:open')).toEqual([[false]])
    expect(document.body.textContent).not.toContain('订单将关闭')
    await wrapper.setProps({ open: false })
    await flushPromises()
    expect(document.querySelector('.cashier-test')).toBeNull()
  })

  it('Escape 直接关闭，不发起关单', async () => {
    const wrapper = mount(EPaymentDialog, { attachTo: document.body, props: { open: true, title: '订单支付' } })
    await flushPromises()
    document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true, cancelable: true }))
    await flushPromises()
    expect(wrapper.emitted('update:open')).toEqual([[false]])
  })

  it('宿主可保留窗口，并重新打开原内容，不触发订单状态更新', async () => {
    const wrapper = mount(EPaymentDialog, {
      attachTo: document.body,
      props: { open: true, title: '确认订单' },
      slots: { default: '<div class="cashier-test">原订单付款码</div>' },
    })
    await flushPromises()
    document.querySelector<HTMLButtonElement>('[aria-label="关闭支付窗口"]')!.click()
    await flushPromises()
    expect(document.querySelector('.cashier-test')).not.toBeNull()
    await wrapper.setProps({ open: false })
    await wrapper.setProps({ open: true })
    await flushPromises()
    expect(document.body.textContent).toContain('原订单付款码')
    expect(wrapper.emitted('statusChange')).toBeUndefined()
  })
})
