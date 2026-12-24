import { flushPromises, mount } from '@vue/test-utils'
import { computed } from 'vue'
import { afterEach, expect, it, vi } from 'vitest'
import { blueLocaleKey } from '../src/core/locale'
import ETimePicker from '../src/forms/ETimePicker.vue'

afterEach(() => { document.body.replaceChildren() })

it('时间输入继承语言、表单属性，拒绝无效或不在步长上的时间并支持清空', async () => {
  const change = vi.fn()
  const view = mount(ETimePicker, {
    props: { modelValue: '09:30', clearable: true, min: '09:15', max: '10:30', step: 900, onChange: change },
    attrs: { name: 'start' },
    global: { provide: { [blueLocaleKey]: computed(() => 'en-US') } },
  })
  const input = view.get('input')
  expect(input.attributes('type')).toBe('text')
  expect(input.attributes('name')).toBe('start')
  for (const value of ['25:00', '10:45', '09:20']) {
    await input.setValue(value)
    await input.trigger('blur')
    expect(input.element.validity.valid).toBe(false)
  }
  expect(view.emitted('update:modelValue')).toBeUndefined()
  expect(change).not.toHaveBeenCalled()
  await input.setValue('09:45')
  expect(input.element.validity.valid).toBe(true)
  expect(view.emitted('update:modelValue')).toEqual([['09:45']])
  await view.get('button[aria-label="Clear time"]').trigger('click')
  expect(view.emitted('update:modelValue')?.at(-1)).toEqual([undefined])
  view.unmount()
})

it('官方弹层支持秒级输入、边界和键盘打开，禁用后关闭', async () => {
  const view = mount(ETimePicker, { attachTo: document.body, props: {
    modelValue: '09:30:15', step: 15, min: '09:30:15', max: '10:05:00',
  } })
  await view.get('input').trigger('keydown', { key: 'ArrowDown', altKey: true })
  await flushPromises()
  const popup = document.querySelector('[data-slot="popover-content"]')!
  expect(popup.classList.contains('bg-popover')).toBe(true)
  const options = (label: string) => [...popup.querySelectorAll<HTMLButtonElement>(`[aria-label="${label}"] button`)]
  const find = (label: string, value: string) => options(label).find(b => b.textContent?.trim() === value)!
  expect(find('小时', '08').disabled).toBe(true)
  expect(find('秒', '00').disabled).toBe(true)
  expect(find('秒', '16').disabled).toBe(true)
  find('秒', '45').click()
  await flushPromises()
  expect(view.emitted('update:modelValue')?.at(-1)).toEqual(['09:30:45'])
  await view.setProps({ disabled: true })
  await flushPromises()
  expect(view.get('input').element.disabled).toBe(true)
  expect(document.querySelector('[data-slot="popover-content"]')).toBeNull()
  view.unmount()
})
