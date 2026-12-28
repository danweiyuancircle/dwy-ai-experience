/** 正式 EUI 提示层不会把完整文本变成多余键盘停靠。 */
import { flushPromises, mount } from '@vue/test-utils'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { defineComponent } from 'vue'
import { ETooltip } from '@/core'

describe('ETooltip 正式 EUI', () => {
  afterEach(() => {
    vi.restoreAllMocks()
    vi.unstubAllGlobals()
  })
  it('仅真实截断文本提供键盘焦点，仍保留完整文本供辅助技术读取', async () => {
    const wrapper = mount(ETooltip, { props: { overflow: true, content: '较长的用户说明' } })
    const text = wrapper.get('span.truncate')
    expect(text.attributes('tabindex')).toBeUndefined()
    Object.defineProperties(text.element, {
      clientWidth: { value: 40 },
      scrollWidth: { value: 200 },
    })
    window.dispatchEvent(new Event('resize'))
    await wrapper.vm.$nextTick()
    expect(text.attributes('tabindex')).toBe('0')
    expect(text.text()).toBe('较长的用户说明')
    wrapper.unmount()
  })

  it('链接仅在内层文字截断时提示，点击仍由链接处理', async () => {
    const click = vi.fn()
    const wrapper = mount(defineComponent({
      components: { ETooltip },
      setup: () => ({ click }),
      template: '<ETooltip overflow content="完整名称"><template #trigger="{ textRef }"><button @click="click"><span :ref="textRef" class="truncate">完整名称</span></button></template></ETooltip>',
    }), { attachTo: document.body })
    const button = wrapper.get('button')
    await button.trigger('focusin')
    expect(document.querySelector('[data-slot="tooltip-content"]')).toBeNull()
    Object.defineProperties(wrapper.get('.truncate').element, { clientWidth: { value: 20 }, scrollWidth: { value: 80 } })
    window.dispatchEvent(new Event('resize'))
    await button.trigger('focusin')
    await flushPromises()
    expect(document.querySelector('[data-slot="tooltip-content"]')?.textContent).toContain('完整名称')
    await button.trigger('click')
    expect(click).toHaveBeenCalledOnce()
    wrapper.unmount()
  })

  it.each(['Enter', ' '])('窄屏用 %s 打开全文，不误触父级行操作', async (key) => {
    vi.stubGlobal('matchMedia', vi.fn((query: string) => ({
      matches: query.includes('max-width'), media: query, onchange: null,
      addEventListener() {}, removeEventListener() {}, addListener() {}, removeListener() {},
      dispatchEvent: () => true,
    })))
    vi.spyOn(HTMLElement.prototype, 'clientWidth', 'get').mockReturnValue(40)
    vi.spyOn(HTMLElement.prototype, 'scrollWidth', 'get').mockReturnValue(200)
    const onRowClick = vi.fn()
    const wrapper = mount(defineComponent({
      components: { ETooltip },
      setup: () => ({ onRowClick }),
      template: '<div @click="onRowClick"><ETooltip overflow content="较长的用户说明" /></div>',
    }), { attachTo: document.body })
    await flushPromises()
    const trigger = wrapper.get('span.truncate')
    const siblings = trigger.element.parentElement!.childElementCount
    await trigger.trigger('keydown', { key })
    await flushPromises()
    expect(trigger.attributes('data-state')).toBe('open')
    expect(trigger.element.parentElement!.childElementCount).toBe(siblings)
    const panel = document.querySelector('[data-slot="tooltip-content"]')!
    expect(panel.textContent).toBe('较长的用户说明')
    expect([...panel.classList]).toEqual(expect.arrayContaining(['bg-foreground', 'text-background']))
    expect(onRowClick).not.toHaveBeenCalled()
    wrapper.unmount()
  })

  it('两行高度溢出时聚焦打开，Escape 关闭，内容和行数变化后重新测量', async () => {
    const wrapper = mount(ETooltip, {
      attachTo: document.body, props: { overflow: true, content: '卡片简介', lines: 2, tooltipClass: 'custom-tip' },
    })
    const trigger = wrapper.get('span.line-clamp-2')
    Object.defineProperties(trigger.element, { clientHeight: { value: 40 }, scrollHeight: { value: 80 } })
    window.dispatchEvent(new Event('resize'))
    await flushPromises()
    await trigger.trigger('focus')
    await flushPromises()
    const panel = document.querySelector('[data-slot="tooltip-content"].custom-tip')
    expect(panel?.textContent).toBe('卡片简介')
    expect(panel?.classList).toContain('select-text')
    document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true }))
    await flushPromises()
    expect(trigger.attributes('aria-expanded')).toBe('false')
    await trigger.trigger('click')
    expect(trigger.attributes('aria-expanded')).toBe('true')
    await wrapper.setProps({ lines: 1, content: '短' })
    await flushPromises()
    expect(trigger.attributes('tabindex')).toBeUndefined()
    expect(document.querySelector('.custom-tip')).toBeNull()
    wrapper.unmount()
  })

  it('触摸进入不预览，点按打开，再次点按关闭', async () => {
    const wrapper = mount(ETooltip, { attachTo: document.body, props: { overflow: true, content: '触屏阅读' } })
    const trigger = wrapper.get('span.truncate')
    Object.defineProperties(trigger.element, { clientWidth: { value: 40 }, scrollWidth: { value: 100 } })
    window.dispatchEvent(new Event('resize'))
    await flushPromises()
    await trigger.trigger('pointerenter', { pointerType: 'touch' })
    expect(trigger.attributes('aria-expanded')).toBe('false')
    await trigger.trigger('click')
    await flushPromises()
    expect(document.querySelector('[data-slot="tooltip-content"]')?.textContent).toBe('触屏阅读')
    const close = document.querySelector<HTMLButtonElement>('[data-slot="tooltip-content"] button[aria-label="关闭"]')!
    close.click()
    await flushPromises()
    expect(trigger.attributes('aria-expanded')).toBe('false')
    await trigger.trigger('click')
    await flushPromises()
    await trigger.trigger('click')
    await flushPromises()
    expect(trigger.attributes('aria-expanded')).toBe('false')
    wrapper.unmount()
  })

  it('可从截断文字移入浮层阅读，点按固定后移出不消失，外部按下关闭', async () => {
    const wrapper = mount(ETooltip, { attachTo: document.body, props: { overflow: true, content: '阅读全文' } })
    const trigger = wrapper.get('span.truncate')
    Object.defineProperties(trigger.element, { clientWidth: { value: 40 }, scrollWidth: { value: 100 } })
    window.dispatchEvent(new Event('resize'))
    await flushPromises()
    await trigger.trigger('pointerenter')
    await flushPromises()
    await trigger.trigger('pointerleave')
    const panel = document.querySelector('[data-slot="tooltip-content"]')!
    panel.dispatchEvent(new Event('pointerenter'))
    await new Promise(resolve => setTimeout(resolve, 220))
    expect(panel.isConnected).toBe(true)
    await trigger.trigger('click')
    panel.dispatchEvent(new Event('pointerleave'))
    await new Promise(resolve => setTimeout(resolve, 220))
    expect(panel.isConnected).toBe(true)
    document.body.dispatchEvent(new MouseEvent('pointerdown', { bubbles: true }))
    await flushPromises()
    expect(panel.isConnected).toBe(false)
    wrapper.unmount()
  })
  it('完整可见文本不增加键盘停靠，截断时才可聚焦查看全文', async () => {
    const filled = mount(ETooltip, {
      props: { overflow: true, content: 'alice@example.com', tooltipClass: 'w-fit' },
      attrs: { class: 'max-w-48' },
    })
    expect(filled.get('span').classes()).toContain('max-w-48')
    const dash = mount(ETooltip, {
      props: { overflow: true, content: '-', emptyText: '-' },
    })
    const blank = mount(ETooltip, {
      props: { overflow: true, content: '' },
    })

    expect(filled.get('span').attributes('role')).toBeUndefined()
    expect(filled.get('span').attributes('tabindex')).toBeUndefined()
    const width = vi.spyOn(HTMLElement.prototype, 'clientWidth', 'get').mockReturnValue(80)
    const scrollWidth = vi.spyOn(HTMLElement.prototype, 'scrollWidth', 'get').mockReturnValue(200)
    window.dispatchEvent(new Event('resize'))
    await filled.vm.$nextTick()
    expect(filled.get('span').attributes('role')).toBe('button')
    expect(filled.get('span').attributes('tabindex')).toBe('0')
    expect(filled.get('span').text()).toBe('alice@example.com')
    expect(dash.get('span').attributes('tabindex')).toBeUndefined()
    expect(dash.text()).toBe('-')
    expect(blank.text()).toBe('—')
    expect(blank.get('span').attributes('tabindex')).toBeUndefined()
    width.mockReturnValue(240)
    window.dispatchEvent(new Event('resize'))
    await filled.vm.$nextTick()
    expect(filled.get('span').attributes('tabindex')).toBeUndefined()
    filled.unmount()
    dash.unmount()
    blank.unmount()
    width.mockRestore()
    scrollWidth.mockRestore()
  })
})
