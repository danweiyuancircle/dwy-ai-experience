// @vitest-environment jsdom
import { act } from 'react'
import { createRoot, type Root } from 'react-dom/client'
import { renderToStaticMarkup } from 'react-dom/server'
import { afterEach, beforeEach, expect, it, vi } from 'vitest'
import { EButton, ECarousel, ECheckbox, EExpandableText, ENumberField, EPinInput, ERadio, ESelect, ETabs, EToggleGroup } from '../src/controls'
import { useRemoteOptions } from '../src/controls/useRemoteOptions'
import { EAutocomplete, EMention, EQuestionnaire, ETagsInput, EWatermark } from '../src/controls'
import { EField, EInput, EInputGroup, ELabel, ENativeSelect, ESlider, ESwitch, EToggle } from '../src/controls'

let host: HTMLDivElement
let root: Root
beforeEach(() => {
  vi.stubGlobal('IS_REACT_ACT_ENVIRONMENT', true)
  host = document.body.appendChild(document.createElement('div'))
  root = createRoot(host)
})
afterEach(() => {
  act(() => root.unmount())
  host.remove()
  vi.unstubAllGlobals()
  vi.useRealTimers()
})

it('blocks repeat clicks while busy, then restores the action', () => {
  const click = vi.fn()
  act(() => root.render(<EButton loading onClick={click}>保存</EButton>))
  const button = host.querySelector('button')!
  expect(button.disabled).toBe(true)
  button.click()
  act(() => root.render(<EButton onClick={click}>保存</EButton>))
  button.click()
  expect(click).toHaveBeenCalledTimes(1)
})

it('preserves the upstream button slot and prevents busy link activation', () => {
  const click = vi.fn()
  act(() => root.render(<EButton asChild loading><a href="#docs" onClick={click}>文档</a></EButton>))
  const link = host.querySelector('a')!
  expect(host.querySelector('button')).toBeNull()
  expect(link.dataset.slot).toBe('button')
  expect(link.getAttribute('aria-disabled')).toBe('true')
  act(() => link.click())
  expect(click).not.toHaveBeenCalled()
  act(() => root.render(<EButton asChild><a href="#docs" onClick={click}>文档</a></EButton>))
  act(() => host.querySelector('a')!.click())
  expect(click).toHaveBeenCalledOnce()
})

it('supports mixed checkboxes and multi-thumb range sliders', () => {
  const change = vi.fn()
  act(() => root.render(<ECheckbox checked="indeterminate" onChange={change}>全部</ECheckbox>))
  const check = host.querySelector<HTMLButtonElement>('[role=checkbox]')!
  expect(check.getAttribute('aria-checked')).toBe('mixed')
  act(() => check.click())
  expect(change).toHaveBeenCalledWith(true)
  const markup = renderToStaticMarkup(<ESlider defaultValue={[20, 80]} aria-label="区间" />)
  expect(markup.match(/data-slot="slider-thumb"/g)).toHaveLength(2)
  expect(renderToStaticMarkup(<ESlider min={3} aria-label="单值" />).match(/data-slot="slider-thumb"/g)).toHaveLength(1)
})

it('uses official input, field and toggle slots', () => {
  act(() => root.render(<>
    <EField label="名称" htmlFor="name" error="不能为空"><EInput id="name" /></EField>
    <EInputGroup prefix="https://" suffix=".com" aria-label="域名" />
    <ELabel htmlFor="type">类别</ELabel>
    <ENativeSelect id="type" options={[{ label: '相片', value: 'photo' }]} />
    <ESwitch>开关</ESwitch><EToggle>加粗</EToggle>
  </>))
  for (const slot of ['field', 'field-label', 'field-error', 'input', 'input-group', 'native-select', 'label', 'switch', 'toggle']) {
    expect(host.querySelector('[data-slot="' + slot + '"]'), slot).toBeTruthy()
  }
})

it('uses Select for single choices and Combobox for filtered choices', () => {
  const options = [{ value: 0, label: '零' }]
  act(() => root.render(<ESelect options={options} defaultValue={0} />))
  expect(host.querySelector('[data-slot=select-trigger]')?.textContent).toContain('零')
  act(() => root.render(<ESelect options={options} defaultValue={0} filterable />))
  expect(host.querySelector('[data-slot=combobox-input], [data-slot=combobox-trigger], [data-slot=combobox]')).toBeTruthy()
})

it('uses the accessible label and leaves controlled check state with the caller', () => {
  const change = vi.fn()
  act(() => root.render(<ECheckbox checked={false} onChange={change}>同意</ECheckbox>))
  act(() => host.querySelector('label')!.click())
  expect(change).toHaveBeenCalledWith(true)
  expect(host.querySelector('[role=checkbox]')?.getAttribute('aria-checked')).toBe('false')
})

it('preserves number and string identities, emits form values and supports clearing', () => {
  const options = [{ label: '数值', value: 0 }, { label: '文本', value: '0' }]
  const change = vi.fn()
  act(() => root.render(<form><ESelect multiple name="id" options={options} defaultValue={[0, '0']} clearable onChange={change} /></form>))
  expect(host.textContent).toContain('数值')
  expect(host.textContent).toContain('文本')
  const trigger = host.querySelector('[data-slot=combobox-trigger]')!
  expect(trigger.classList.contains('pr-10')).toBe(true)
  expect(new FormData(host.querySelector('form')!).getAll('id')).toEqual(['0', '0'])
  act(() => host.querySelector<HTMLButtonElement>('button[aria-label="清空"]')!.click())
  expect(change).toHaveBeenCalledWith([])
  expect(trigger.classList.contains('pr-10')).toBe(false)
  expect(host.querySelector('button[aria-label="清空"]')).toBeNull()
  expect(new FormData(host.querySelector('form')!).has('id')).toBe(false)
})

it('chooses the first enabled tab and renders its panel', () => {
  act(() => root.render(<ETabs items={[
    { value: 'a', label: '禁用', disabled: true },
    { value: 'b', label: '设置', content: '设置内容' },
  ]} />))
  expect(host.querySelector('[role=tab][aria-selected=true]')?.textContent).toBe('设置')
  expect(host.querySelector('[role=tabpanel]:not([hidden])')?.textContent).toBe('设置内容')
})

it('keeps decimal steps within the native range', () => {
  const change = vi.fn()
  act(() => root.render(<ENumberField aria-label="数量" defaultValue={0.2} min={0} max={0.3} step={0.1} onChange={change} />))
  const add = host.querySelector<HTMLButtonElement>('button[aria-label="增加"]')!
  act(() => add.click())
  expect(change).toHaveBeenCalledWith(0.3)
  expect(add.disabled).toBe(true)
})

it('filters pasted digits, keeps leading zeros and signals completion', () => {
  const complete = vi.fn()
  act(() => root.render(<EPinInput aria-label="验证码" length={4} onComplete={complete} />))
  const input = host.querySelector('input')!
  act(() => {
    const event = new Event('paste', { bubbles: true, cancelable: true })
    Object.defineProperty(event, 'clipboardData', { value: { getData: () => '0-1234' } })
    input.dispatchEvent(event)
  })
  expect(input.value).toBe('0123')
  expect(complete).toHaveBeenCalledWith('0123')
})

it('returns the selected toggle values in multiple mode', () => {
  const change = vi.fn()
  act(() => root.render(<EToggleGroup multiple options={[{ label: '左', value: 'left' }]} onChange={change} />))
  act(() => host.querySelector('button')!.click())
  expect(change).toHaveBeenCalledWith(['left'])
})

it('submits the unquoted radio value before hydration', () => {
  host.innerHTML = renderToStaticMarkup(<form><ERadio name="mode" defaultValue="auto" options={[{ label: '自动', value: 'auto' }]} /></form>)
  expect(new FormData(host.querySelector('form')!).get('mode')).toBe('auto')
})

it('moves between slides with arrow keys and leaves nested inputs alone', () => {
  vi.stubGlobal('matchMedia', () => ({ matches: false, addEventListener: vi.fn(), removeEventListener: vi.fn() }))
  for (const observer of ['ResizeObserver', 'IntersectionObserver']) {
    vi.stubGlobal(observer, class { observe = vi.fn(); unobserve = vi.fn(); disconnect = vi.fn() })
  }
  act(() => root.render(<ECarousel items={['第一项', <input key="edit" aria-label="编辑" />]} />))
  const key = () => new KeyboardEvent('keydown', { key: 'ArrowRight', bubbles: true, cancelable: true })
  act(() => { host.querySelector('[role=region]')!.dispatchEvent(key()) })
  expect(host.querySelector('input')).toBeTruthy()
  const nested = key()
  act(() => { host.querySelector('input')!.dispatchEvent(nested) })
  expect(nested.defaultPrevented).toBe(false)
})

it('expands text without splitting supplementary characters', () => {
  act(() => root.render(<EExpandableText text="𠮷野家" maxLength={1} />))
  expect(host.textContent).toContain('𠮷…')
  act(() => host.querySelector('button')!.click())
  expect(host.textContent).toContain('𠮷野家')
})

it('debounces remote search, discards late results and reports failures', async () => {
  vi.useFakeTimers()
  type Options = { label: string; value: string }[]
  const resolve = new Map<string, (options: Options) => void>()
  const remote = vi.fn((query: string, _signal: AbortSignal) => {
    if (query === 'error') return Promise.reject(new Error('timeout'))
    return new Promise<Options>(done => resolve.set(query, done))
  })
  function Results({ query }: { query: string }) {
    const state = useRemoteOptions(query, remote)
    return state?.error ? 'error' : state?.items[0]?.label
  }
  const run = async (query: string) => {
    act(() => root.render(<Results query={query} />))
    await act(() => vi.advanceTimersByTimeAsync(250))
  }
  act(() => root.render(<Results query="skip" />))
  await run('first')
  await run('second')
  expect(remote).toHaveBeenCalledTimes(2)
  expect(remote.mock.calls[0][1].aborted).toBe(true)
  await act(async () => resolve.get('second')!([{ label: '最新', value: 'second' }]))
  await act(async () => resolve.get('first')!([{ label: '旧值', value: 'first' }]))
  expect(host.textContent).toBe('最新')
  await run('error')
  expect(host.textContent).toBe('error')
})

function typeAndEnter(text: string) {
  const input = host.querySelector('input')!
  act(() => {
    Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value')!.set!.call(input, text)
    input.dispatchEvent(new Event('input', { bubbles: true }))
  })
  act(() => { input.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true })) })
}

it('adds unique trimmed tags and supports removal', () => {
  const change = vi.fn()
  act(() => root.render(<ETagsInput onChange={change} />))
  expect(host.querySelector('[data-slot=input-group-control]')).toBeTruthy()
  typeAndEnter(' 青色 ')
  typeAndEnter('青色')
  expect(change).toHaveBeenCalledTimes(1)
  expect(change).toHaveBeenCalledWith(['青色'])
  act(() => host.querySelector('button')!.click())
  expect(change).toHaveBeenLastCalledWith([])
})

it('inserts the highlighted mention on enter', () => {
  act(() => root.render(<EMention options={[{ label: '小张', value: 'zhang' }]} />))
  typeAndEnter('交给 @zh')
  expect(host.querySelector('input')!.value).toBe('交给 @zhang ')
})

it('preserves other questionnaire answers when changing an option', () => {
  const change = vi.fn()
  act(() => root.render(<EQuestionnaire questions={[{ key: 'mode', label: '版式', options: [{ label: '竖版', value: 'portrait' }] }]}
    value={{ artist: '李' }} onChange={change} />))
  act(() => host.querySelector('button')!.click())
  expect(change).toHaveBeenCalledWith({ artist: '李', mode: 'portrait' })
})

it('escapes watermark text in SVG data', () => {
  act(() => root.render(<EWatermark content="<tag>&">文档</EWatermark>))
  expect(decodeURIComponent(host.querySelector<HTMLElement>('[aria-hidden]')!.style.backgroundImage)).toContain('&lt;tag&gt;&amp;')
})

it('自动补全使用可编辑弹层，保留非候选文本和表单值', async () => {
  await act(async () => root.render(<form><EAutocomplete options={[]} defaultValue="任意词" name="query"/></form>))
  expect(host.querySelector('datalist')).toBeNull()
  expect(host.querySelector('input[role="combobox"]')).not.toBeNull()
  expect(new FormData(host.querySelector('form')!).get('query')).toBe('任意词')
})
