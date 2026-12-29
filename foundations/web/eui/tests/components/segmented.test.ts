import { mount } from '@vue/test-utils'
import { expect, it } from 'vitest'
import { h } from 'vue'
import { ESegmented, ETabs, EToggleGroup, EToggleGroupItem } from '../../src'

const options = [{ label: '全部', value: 'all', count: 0 }, { label: '网页', value: 'web', count: 3 }]

it('单选重复点击不取消，外部可清空快捷档，计数保留零', async () => {
  const view = mount(ESegmented, { props: { label: '渠道', modelValue: 'all', options } })
  expect(view.get('[role="group"]').attributes('aria-label')).toBe('渠道')
  const [all, web] = view.findAll('button')
  expect(all!.text()).toBe('全部 0')
  expect(web!.text()).toBe('网页 3')
  await all!.trigger('click')
  expect(view.emitted('update:modelValue')).toBeUndefined()
  await web!.trigger('click')
  expect(view.emitted('update:modelValue')).toEqual([['web']])
  await view.setProps({ modelValue: 'web' })
  expect(web!.attributes('aria-pressed')).toBe('true')
  await view.setProps({ modelValue: '' })
  expect(view.find('[aria-pressed="true"]').exists()).toBe(false)
})

it('分段沿用 Toggle Group 默认样式，只有 ETabs 生成内容面板', () => {
  const single = mount(ESegmented, { props: { options, modelValue: 'web' }, attrs: { 'aria-label': '来源' } })
  const tabs = mount(ETabs, { props: { items: [{ label: '概览', key: 'home' }], modelValue: 'home' }, slots: { 'tab-home': '面板内容' } })
  expect(single.get('[role="group"]').attributes('aria-label')).toBe('来源')
  expect(single.find('[role="tabpanel"]').exists()).toBe(false)
  expect(tabs.get('[role="tabpanel"]').text()).toBe('面板内容')
  const original = mount(EToggleGroup, {
    props: { type: 'single', modelValue: 'web' },
    slots: { default: () => options.map(option => h(EToggleGroupItem, { value: option.value })) },
  })
  expect(single.get('[role="group"]').classes()).toEqual(original.classes())
  expect(single.findAll('button').map(item => item.classes())).toEqual(original.findAll('button').map(item => item.classes()))
  expect(tabs.get('[role="tablist"]').classes()).toContain('bg-muted')
})
