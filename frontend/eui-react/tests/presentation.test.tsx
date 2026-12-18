// @vitest-environment jsdom
import { act } from 'react'
import { createRoot } from 'react-dom/client'
import { renderToStaticMarkup } from 'react-dom/server'
import { afterEach, beforeEach, expect, it, vi } from 'vitest'
import { EAccordion, EAlert, EBadge, ECard, EProgress } from '../src/controls/display'
import { ECarousel } from '../src/controls/navigation'
import { EChart } from '../src/charts'

const panels = [
  { value: 'a', label: '预订', content: '三日内发货' },
  { value: 'b', label: '配送', content: '自取或快递' },
  { value: 'c', label: '禁用', disabled: true },
]
const host = document.createElement('div')
let root: ReturnType<typeof createRoot>
beforeEach(() => {
  vi.stubGlobal('IS_REACT_ACT_ENVIRONMENT', true)
  document.body.append(host)
  root = createRoot(host)
})
afterEach(() => {
  act(() => root.unmount())
  host.remove()
  vi.unstubAllGlobals()
})

it('多开折叠面板按数组通知，保留先前选项，忽略禁用项', () => {
  const changed = vi.fn()
  act(() => root.render(<EAccordion multiple items={panels} defaultValue={['a']} onChange={changed}/>))
  const [first, second, disabled] = host.querySelectorAll('button')
  act(() => second.click())
  expect(changed).toHaveBeenLastCalledWith(['a', 'b'])
  expect(first.getAttribute('aria-expanded')).toBe('true')
  act(() => disabled.click())
  expect(changed).toHaveBeenCalledTimes(1)
  act(() => first.click())
  expect(changed).toHaveBeenLastCalledWith(['b'])
})

it('单开模式允许禁止全部收起，受控展开以外部值为准', () => {
  const changed = vi.fn()
  act(() => root.render(<EAccordion items={panels} value="a" collapsible={false} onChange={changed}/>))
  const [first, second] = host.querySelectorAll('button')
  act(() => first.click())
  expect(changed).not.toHaveBeenCalled()
  act(() => second.click())
  expect(changed).toHaveBeenCalledWith('b')
  expect(first.getAttribute('aria-expanded')).toBe('true')
})

it('保留公告级别、状态色及进度的可访问值', () => {
  act(() => root.render(<ECard title="进度">
    <EAlert>处理中</EAlert><EBadge variant="success">可用</EBadge>
    <EProgress aria-label="处理进度" value={42}/>
  </ECard>))
  expect(host.querySelector('[role=status]')?.textContent).toBe('处理中')
  expect(host.querySelector('.bg-success')?.textContent).toBe('可用')
  expect(host.querySelector('[role=progressbar]')?.getAttribute('aria-valuenow')).toBe('42')
})

it('轮播预渲染所有幻灯片，单张不提供翻页按钮', () => {
  host.innerHTML = renderToStaticMarkup(<ECarousel items={['版画', '水彩']}/>)
  expect(host.querySelectorAll('[role=group]')).toHaveLength(2)
  expect(renderToStaticMarkup(<ECarousel items={['版画']}/>)).not.toContain('<button')
  expect(renderToStaticMarkup(<ECarousel items={[]}/>)).toBe('')
})

it('图表保留原始负值与零的读屏说明，空序列返回空状态', () => {
  for (const type of ['bar', 'line'] as const) {
    const html = renderToStaticMarkup(<EChart label="变化" type={type}
      data={[{label:'周一', value:-2}, {label:'周二', value:0}]}/>)
    expect(html).toContain('data-slot="chart"')
    expect(html).toContain('周一 -2')
    expect(html).toContain('周二 0')
  }
  expect(renderToStaticMarkup(<EChart label="变化" data={[]}/>)).toContain('暂无数据')
})
