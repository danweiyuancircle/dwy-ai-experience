/**
 * EChartCard：标题右侧放切换，说明在图上方。
 */
import { mount } from '@vue/test-utils'
import { describe, expect, it } from 'vitest'
import { EChartCard } from '../../../../src/admin/components'

describe('EChartCard', () => {
  it('有说明和右侧插槽时都渲染', () => {
    const wrapper = mount(EChartCard, {
      props: { title: '用户增长', description: '含今天' },
      slots: { extra: '<button class="days">近 7 天</button>', default: '<div class="plot" />' },
    })

    expect(wrapper.get('[data-slot="card-title"]').text()).toBe('用户增长')
    const action = wrapper.get('button.days')
    expect(action.text()).toBe('近 7 天')
    expect(action.element.previousElementSibling).toBe(wrapper.get('[data-slot="card-title"]').element)
    expect(wrapper.text()).toContain('含今天')
    expect(wrapper.find('.plot').exists()).toBe(true)
  })

  it('没写说明和右侧时不留空位', () => {
    const wrapper = mount(EChartCard, {
      props: { title: '每日日活' },
    })

    expect(wrapper.get('[data-slot="card-title"]').element.nextElementSibling).toBeNull()
    expect(wrapper.find('p').exists()).toBe(false)
  })
})
