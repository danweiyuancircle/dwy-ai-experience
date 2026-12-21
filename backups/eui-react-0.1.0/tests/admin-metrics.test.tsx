// @vitest-environment jsdom
import { act } from 'react'
import { createRoot } from 'react-dom/client'
import { renderToStaticMarkup } from 'react-dom/server'
import { expect, it, vi } from 'vitest'
import { EAreaChart, EStatCard } from '../src/admin/metrics'

it('指标卡保留零值和负增长', () => {
  const html = renderToStaticMarkup(<EStatCard label="新增客户" value={0} change={-20} />)
  expect(html).toContain('>0<')
  expect(html).toContain('-20%')
})

it('日期区间以最后一个数据日为准，切换七天后剔除第八天并保留边界', () => {
  vi.stubGlobal('IS_REACT_ACT_ENVIRONMENT', true)
  vi.stubGlobal('matchMedia', () => ({ addEventListener() {}, removeEventListener() {} }))
  vi.stubGlobal('ResizeObserver', class { observe() {} disconnect() {} unobserve() {} })
  const bounds = vi.spyOn(HTMLElement.prototype, 'getBoundingClientRect').mockReturnValue(new DOMRect(0, 0, 800, 250))
  const host = document.createElement('div')
  const root = createRoot(host)
  try {
    const data = ['2024-02-28', '2024-02-29', '2024-03-06'].map(date => ({ date, desktop: 1, mobile: 0 }))
    act(() => root.render(<EAreaChart title="访问量" data={data}/>))
    const summary = () => host.querySelector('table')!.textContent
    expect(summary()).toContain('2024-02-28')
    const week = [...host.querySelectorAll('button')].find(button => button.textContent === '近 7 天')!
    act(() => week.click())
    expect(summary()).not.toContain('2024-02-28')
    expect(summary()).toContain('2024-02-29')
    expect(summary()).toContain('2024-03-06')
    act(() => week.click())
    expect(week.getAttribute('aria-checked')).toBe('true')
  } finally {
    act(() => root.unmount())
    bounds.mockRestore()
    vi.unstubAllGlobals()
  }
})
