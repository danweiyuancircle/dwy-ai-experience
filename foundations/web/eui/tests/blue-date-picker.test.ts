import { mount, flushPromises } from '@vue/test-utils'
import { expect, it } from 'vitest'
import EDatePicker from '../src/forms/EDatePicker.vue'

it('日期通过主题日历选取，限制范围并保持本地日历日', async () => {
  const view = mount(EDatePicker, {
    attachTo: document.body,
    props: {
      modelValue: '2026-12-18T12:00:00', min: '2026-12-17', max: '2026-12-21',
      disabledDate: date => date.getDate() === 19, clearable: true,
    },
    attrs: { name: 'birthday', 'aria-label': '生日' },
  })
  try {
    const input = view.get('input')
    expect(input.attributes('type')).not.toBe('date')
    expect(input.element.value).toBe('2026-12-18')
    expect(input.attributes('name')).toBe('birthday')
    expect(input.attributes('aria-label')).toBe('生日')
    await view.get('[data-slot="popover-trigger"]').trigger('click')
    await flushPromises()
    const day = (value: number) => document.querySelector<HTMLButtonElement>(
      `[data-slot="popover-content"] [data-slot="calendar"] [data-value="2026-12-${value}"]`,
    )!
    expect(day(18).hasAttribute('data-selected')).toBe(true)
    for (const value of [16, 19, 22]) expect(day(value).hasAttribute('data-disabled')).toBe(true)
    day(20).click()
    await flushPromises()
    expect(view.emitted('update:modelValue')).toEqual([['2026-12-20']])
    expect(view.emitted('change')).toHaveLength(1)
    expect(view.get('[data-slot="popover-trigger"]').attributes('aria-expanded')).toBe('false')
    await view.get('[aria-label="清空日期"]').trigger('click')
    expect(view.emitted('update:modelValue')?.[1]).toEqual([undefined])
  } finally { view.unmount() }
})

it('手输只提交完整、有效且允许的日期，禁用后不能打开日历', async () => {
  const view = mount(EDatePicker, { props: { min: '2024-02-01', max: '2024-03-01', disabledDate: date => date.getDate() === 28 } })
  const input = view.get('input')
  for (const text of ['2024-0', '2024-02-30', '2024-01-31', '2024-03-02', '2024-02-28']) {
    await input.setValue(text)
    expect(input.element.checkValidity()).toBe(false)
  }
  expect(view.emitted('update:modelValue')).toBeUndefined()
  await input.setValue('2024-02-29')
  expect(input.element.checkValidity()).toBe(true)
  await input.setValue('')
  expect(view.emitted('update:modelValue')).toEqual([['2024-02-29'], ['']])
  await view.setProps({ disabled: true })
  expect(view.get('[data-slot="popover-trigger"]').attributes('disabled')).toBeDefined()
  expect(input.element.disabled).toBe(true)
  view.unmount()
})

it('初始值越界阻止表单提交，纠正约束后可通过键盘按下 Alt+下箭头打开', async () => {
  const view = mount(EDatePicker, { attachTo: document.body, props: { modelValue: '2026-12-01', min: '2026-12-02' } })
  try {
    const input = view.get('input')
    expect(input.element.checkValidity()).toBe(false)
    expect(input.attributes('aria-invalid')).toBe('true')
    await view.setProps({ min: '2026-12-01' })
    expect(input.element.checkValidity()).toBe(true)
    await input.trigger('keydown', { key: 'ArrowDown', altKey: true })
    await flushPromises()
    expect(document.querySelector('[data-slot="calendar"]')).not.toBeNull()
    await view.setProps({ disabled: true })
    expect(view.get('[data-slot="popover-trigger"]').attributes('aria-expanded')).toBe('false')
  } finally { view.unmount() }
})

it('日期步长以 min 为起点，跨月手输遵守相同约束', async () => {
  const view = mount(EDatePicker, { props: { min: '2024-02-28', step: '2' } })
  const input = view.get('input')
  await input.setValue('2024-02-29')
  expect(input.element.checkValidity()).toBe(false)
  await input.setValue('2024-03-01')
  expect(view.emitted('update:modelValue')).toEqual([['2024-03-01']])
  view.unmount()
})
