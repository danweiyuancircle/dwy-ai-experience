import { createApp, h, reactive, ref } from 'vue'
import { expect, it, vi } from 'vitest'
import { z } from 'zod'
import { EAutocomplete, EDatePicker, EForm, EFormItem, ETextarea, ESwitch, ENumberField, ESelect, type EFormExpose } from '../src/forms'

it('异步建议只接受当前输入的结果', async () => {
  // jsdom 没有布局，Reka 选中首条后仍会请求滚动。
  const scroll = vi.fn()
  Object.defineProperty(HTMLElement.prototype, 'scrollIntoView', { configurable: true, value: scroll })
  const el = document.body.appendChild(document.createElement('div'))
  const value = ref('')
  const previous = Promise.withResolvers<{ label: string; value: string }[]>()
  const fetchSuggestions = vi.fn((query: string) => query === 'a' ? previous.promise : Promise.resolve([{ value: '2', label: '当前结果' }]))
  const app = createApp(() => h(EAutocomplete, { modelValue: value.value, fetchSuggestions, 'onUpdate:modelValue': text => { value.value = text } }))
  app.mount(el)
  try {
    const input = el.querySelector('input')!
    for (const text of ['a', 'ab']) {
      input.value = text
      input.dispatchEvent(new Event('input'))
      await vi.waitFor(() => expect(fetchSuggestions).toHaveBeenCalledWith(text))
    }
    await vi.waitFor(() => expect(document.body.textContent).toContain('当前结果'))
    previous.resolve([{ value: '1', label: '过期结果' }])
    await previous.promise
    await new Promise(resolve => setTimeout(resolve))
    expect(document.body.textContent).not.toContain('过期结果')
  } finally {
    app.unmount()
    el.remove()
    Reflect.deleteProperty(HTMLElement.prototype, 'scrollIntoView')
  }
})

it('试用截止日按日历日显示，清空传回 undefined', () => {
  const el = document.createElement('div')
  const update = vi.fn()
  const app = createApp(() => h(EDatePicker, {
    modelValue: '2026-12-18T12:00:00', clearable: true, 'onUpdate:modelValue': update,
  }))
  app.mount(el)
  expect(el.querySelector('input')?.value).toBe('2026-12-18')
  el.querySelector<HTMLButtonElement>('button[aria-label="清空日期"]')!.click()
  expect(update).toHaveBeenCalledWith(undefined)
  app.unmount()
})

it.each([
  z.object({ title: z.string().min(1, '请输入标题') }),
  { title: [{ validator: (_: unknown, value: unknown) => !!value || new Error('请输入标题') }] },
])('错误关联控件，修正后才提交模型', async rules => {
  const el = document.createElement('div')
  const model = reactive({ title: '' })
  const form = ref<EFormExpose>()
  const submit = vi.fn()
  const app = createApp(() => h(EForm, { model, rules, ref: form, onSubmit: submit }, () =>
    h(EFormItem, { prop: 'title', label: '标题' }, () => h(ETextarea, { modelValue: model.title }))))
  app.mount(el)
  expect(await form.value!.validate()).toBe(false)
  expect(el.querySelector('textarea')?.getAttribute('aria-describedby')).toBe(el.querySelector('[role=alert]')?.id)
  expect(el.textContent).toContain('请输入标题')
  model.title = '教程'
  el.querySelector('form')!.dispatchEvent(new Event('submit'))
  await vi.waitFor(() => expect(submit).toHaveBeenCalledWith(model))
  expect(el.textContent).not.toContain('请输入标题')
  app.unmount()
})

it('数值清空和零值不同，开关派发布尔值，选项值保留数字类型', () => {
  const el = document.createElement('div')
  const change = vi.fn()
  const numeric = vi.fn()
  const app = createApp(() => [
    h(ENumberField, { modelValue: 10, 'onUpdate:modelValue': numeric }),
    h(ESwitch, { label: '优惠', onChange: change }),
    h(ESelect, { options: [{ value: 0, label: '全部' }], modelValue: 0 }),
  ])
  app.mount(el)
  const input = el.querySelector('input[type=number]') as HTMLInputElement
  for (const value of ['0', '']) {
    input.value = value
    input.dispatchEvent(new Event('input'))
  }
  expect(numeric.mock.calls).toEqual([[0], [undefined]])
  el.querySelector<HTMLButtonElement>('[role=switch]')!.click()
  expect(change).toHaveBeenCalledWith(true)
  expect(el.textContent).toContain('全部')
  app.unmount()
})
