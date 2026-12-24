import { mount } from '@vue/test-utils'
import { nextTick } from 'vue'
import { expect, it } from 'vitest'
import ERecordPeriod from '../src/admin/blocks/ERecordPeriod.vue'
import ESegmentedFilter from '../src/admin/blocks/ESegmentedFilter.vue'
import { EDatePicker } from '../src/forms'

const presets = [{ label: '全部', value: 'all' }, { label: '12 月', value: 'dec' }]

it('选择完整区间才生效，清空任一端解除区间且不重复提交', async () => {
  const view = mount(ERecordPeriod, { props: { preset: 'all', presets } })
  const [start, end] = view.findAllComponents(EDatePicker)
  start.vm.$emit('update:modelValue', '2026-12-01')
  await nextTick()
  expect(view.emitted('update:range')).toBeUndefined()
  end.vm.$emit('update:modelValue', '2026-12-31')
  await nextTick()
  expect(view.emitted('update:range')).toEqual([[['2026-12-01', '2026-12-31']]])
  await view.setProps({ range: ['2026-12-01', '2026-12-31'], preset: '' })
  view.findAllComponents(EDatePicker)[1].vm.$emit('update:modelValue', undefined)
  await nextTick()
  expect(view.emitted('update:range')).toEqual([[['2026-12-01', '2026-12-31']], [null]])
  expect(view.findAll('input').map(input => input.element.value)).toEqual(['', ''])
  view.unmount()
})

it('倒序日期不提交，切回快捷档丢弃尚未提交的日期', async () => {
  const view = mount(ERecordPeriod, { props: { preset: 'all', presets, range: null } })
  const [start, end] = view.findAllComponents(EDatePicker)
  start.vm.$emit('update:modelValue', '2026-12-20')
  end.vm.$emit('update:modelValue', '2026-12-01')
  await nextTick()
  expect(view.get('[role=alert]').text()).toContain('开始日期不能晚于结束日期')
  expect(view.emitted('update:range')).toBeUndefined()
  view.getComponent(ESegmentedFilter).vm.$emit('update:modelValue', 'dec')
  await view.setProps({ preset: 'dec' })
  expect(view.findAll('input').map(input => input.element.value)).toEqual(['', ''])
  expect(view.emitted('update:preset')).toEqual([['dec']])
  view.unmount()
})

it('手输日期无效时，另一端不能与旧值组成区间', async () => {
  const view = mount(ERecordPeriod, { props: { preset: '', presets, range: ['2026-12-01', '2026-12-31'] } })
  const [start, end] = view.findAll('input')
  await start.setValue('2026-12-99')
  await end.setValue('2026-12-20')
  expect(view.emitted('update:range')).toBeUndefined()
  await start.setValue('2026-12-02')
  expect(view.emitted('update:range')).toEqual([[['2026-12-02', '2026-12-20']]])
  view.unmount()
})
