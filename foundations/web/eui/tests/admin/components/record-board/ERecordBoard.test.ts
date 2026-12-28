/**
 * ERecordBoard：说明、筛选、汇总、明细四区。缺的区不渲染。
 */
import { mount } from '@vue/test-utils'
import { describe, expect, it } from 'vitest'
import { ERecordBoard, ERecordMetric } from '../../../../src/admin/components'
import { ERecordBoard as Board, ERecordMetric as Metric } from '../../../../src/admin/blocks'

describe('ERecordBoard', () => {
  it('示例与公开包共用实现，独立操作区不占用筛选、标题和明细空间', () => {
    expect(Board).toBe(ERecordBoard)
    expect(Metric).toBe(ERecordMetric)
    const wrapper = mount(ERecordBoard, {
      props: { summaryTitle: '汇总' },
      slots: { actions: '<button>刷新</button>' },
    })
    expect(wrapper.get('.record-board-actions').text()).toBe('刷新')
    expect(wrapper.find('.record-board-filters, .record-board-summary, .record-board-body').exists()).toBe(false)
  })

  it('自定义汇总保留卡片原有布局，仅指标启用紧凑横排', () => {
    const wrapper = mount(ERecordBoard, { slots: { summary: '<div data-slot="card">自有卡片</div>' } })
    expect(wrapper.get('.record-board-metrics > [data-slot=card]').text()).toBe('自有卡片')
    expect(wrapper.get('.record-board-metrics').classes()).not.toContain('flex')
    expect(wrapper.find('h2').exists()).toBe(false)
  })

  it('四区按说明、筛选、汇总、明细排列', () => {
    const wrapper = mount(ERecordBoard, {
      props: { summaryTitle: '按当前筛选汇总' },
      slots: {
        notice: '<p class="notice-mark">说明</p>',
        filters: '<button class="filter-mark">本月</button>',
        actions: '<button>说明</button>',
        summary: '<span class="metric-mark">12</span>',
        default: '<div class="table-mark">表</div>',
      },
    })

    const text = wrapper.text()
    expect(text.indexOf('说明')).toBeLessThan(text.indexOf('本月'))
    expect(text.indexOf('本月')).toBeLessThan(text.indexOf('按当前筛选汇总'))
    expect(text.indexOf('按当前筛选汇总')).toBeLessThan(text.indexOf('表'))
    expect(wrapper.find('.record-board-filters').find('button.filter-mark').exists()).toBe(true)
    expect(wrapper.find('.record-board-summary').text()).toContain('12')
    expect(wrapper.get('.record-board-toolbar .record-board-actions').classes()).toContain('ml-auto')
    expect(wrapper.get('.record-board-toolbar .record-board-filters').text()).toBe('本月')
    expect(wrapper.get('.record-board-filters').classes()).toContain('basis-36')
    expect(wrapper.get('.record-board-summary h2').text()).toBe('按当前筛选汇总')
    expect(wrapper.find('[data-slot="card"]').exists()).toBe(false)
    expect(wrapper.find('.bg-muted').exists()).toBe(false)
    expect(wrapper.find('.record-board-body').classes()).toContain('flex-1')
    expect(wrapper.find('.table-mark').exists()).toBe(true)
  })

  it('没传说明和汇总时不渲染这两区', () => {
    const wrapper = mount(ERecordBoard, {
      slots: { default: '<div class="table-mark">表</div>' },
    })

    expect(wrapper.find('.record-board-notice').exists()).toBe(false)
    expect(wrapper.find('.record-board-toolbar').exists()).toBe(false)
    expect(wrapper.find('.record-board-filters').exists()).toBe(false)
    expect(wrapper.find('.record-board-summary').exists()).toBe(false)
    expect(wrapper.find('.table-mark').exists()).toBe(true)
  })
})

describe('ERecordMetric', () => {
  it('展示标签和值，danger 才强调数值', () => {
    const plain = mount(ERecordMetric, { props: { label: '请求次数', value: 12345 } })
    const danger = mount(ERecordMetric, { props: { label: '失败留痕', value: 2, tone: 'danger' } })

    expect(plain.text()).toContain('请求次数')
    expect(plain.text()).toContain((12345).toLocaleString())
    expect(plain.classes()).not.toContain('text-destructive')
    expect(plain.classes()).toEqual(expect.arrayContaining(['w-1/2', '@min-[40rem]:w-auto']))
    expect(danger.text()).toContain('2')
    expect(danger.classes()).toContain('text-destructive')
  })
})
