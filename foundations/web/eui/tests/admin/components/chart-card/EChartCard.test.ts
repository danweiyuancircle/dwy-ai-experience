/**
 * EChartCard：标题右侧放切换，说明在图上方。
 */
import { mount } from '@vue/test-utils'
import { h } from 'vue'
import { describe, expect, it, vi } from 'vitest'
import { EChartCard } from '../../../../src/admin/components'

describe('EChartCard', () => {
  it('有说明和右侧插槽时都渲染', async () => {
    const onClick = vi.fn()
    const wrapper = mount(EChartCard, {
      props: { title: '用户增长', description: '含今天' },
      slots: { extra: () => h('button', { onClick }, '近 7 天'), default: '<div class="plot" />' },
    })

    const header = wrapper.get('[data-slot="card-header"]')
    expect(header.get('[data-slot="card-title"]').text()).toBe('用户增长')
    const action = header.get('[data-slot="card-action"] button')
    expect(action.text()).toBe('近 7 天')
    await action.trigger('click')
    expect(onClick).toHaveBeenCalledOnce()
    expect(wrapper.text()).toContain('含今天')
    expect(wrapper.find('.plot').exists()).toBe(true)
  })

  it('没写说明和右侧时不留空位', () => {
    const wrapper = mount(EChartCard, {
      props: { title: '每日日活' },
    })

    expect(wrapper.find('[data-slot="card-action"]').exists()).toBe(false)
    expect(wrapper.find('p').exists()).toBe(false)
  })
})
