import { mount } from '@vue/test-utils'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { EExpandableText } from '@/components/expandable-text'

afterEach(() => vi.restoreAllMocks())

describe('EExpandableText', () => {
  function layout(columns: number) {
    vi.spyOn(HTMLElement.prototype, 'getBoundingClientRect').mockImplementation(function (this: HTMLElement) {
      const lines = (this.textContent ?? '').split('\n')
      const height = lines.reduce((n, line) => n + Math.max(1, Math.ceil([...line].length / columns)), 0)
      return { width: columns, height } as DOMRect
    })
  }

  it('整两行不显示操作', () => {
    layout(5)
    const wrapper = mount(EExpandableText, { props: { text: '1234567890' } })
    expect(wrapper.find('button').exists()).toBe(false)
  })

  it('为行尾操作留位，支持收起，切换内容重置展开状态', async () => {
    layout(5)
    const text = '123456789012345'
    const wrapper = mount(EExpandableText, { props: { text } })
    await wrapper.vm.$nextTick()
    const button = wrapper.get('button')
    expect(wrapper.text()).toBe('1234567…展开')
    expect(button.attributes('aria-expanded')).toBe('false')
    await button.trigger('click')
    expect(wrapper.text()).toBe(text + '收起')
    await button.trigger('click')
    expect(wrapper.text()).toBe('1234567…展开')
    await button.trigger('click')
    await wrapper.setProps({ text: '短文' })
    await wrapper.vm.$nextTick()
    expect(wrapper.text()).toBe('短文')
    expect(wrapper.find('button').exists()).toBe(false)
  })

  it('单行截断不拆分组合字符，保留换行', async () => {
    layout(5)
    const wrapper = mount(EExpandableText, { props: { text: 'Ae\u0301中文\n详情', rows: 1 } })
    await wrapper.vm.$nextTick()
    expect(wrapper.text()).toBe('A…展开')
    await wrapper.get('button').trigger('click')
    expect(wrapper.text()).toContain('Ae\u0301中文\n详情')
  })
})
