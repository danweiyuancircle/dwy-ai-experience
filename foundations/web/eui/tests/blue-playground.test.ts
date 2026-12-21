import { flushPromises, mount } from '@vue/test-utils'
import ECloud from '../cloud/ECloud.vue'
import { expect, it, vi } from 'vitest'
import * as blue from '../src/blue'
import { shapes } from '../playground/preview/shapes'
import { entries } from '../playground/preview/library'
import ESample from '../playground/preview/ESample.vue'

it('菜单和切换控件的每个预览形态均渲染对应组件', () => {
  for (const name of ['EMenu', 'EToggle', 'EToggleGroup', 'EToggleGroupItem'] as const) {
    for (const shape of shapes[name]) {
      const sample = mount(ESample, { props: { name, shape, disabled: false, size: 'default', loading: false } })
      expect(sample.findComponent(blue[name]).exists(), name + shape).toBe(true)
      sample.unmount()
    }
  }
})

it('每个公开组件和消息函数有且仅有一个入口', () => {
  expect(Object.keys(shapes).sort()).toEqual(Object.keys(blue).sort())
  for (const entry of entries) {
    const options = shapes[entry.name]
    expect(new Set(options).size, entry.name).toBe(options.length)
    expect(options.length, entry.name).toBeGreaterThan(1)
  }
  expect(entries.map(item => item.name).sort()).toEqual(Object.keys(blue).sort())
})

it('Cloud 深链接按父菜单展开，详情面包屑保留可返回的列表链接', async () => {
  const original = location.href
  const title = document.title
  const scroll = vi.spyOn(window, 'scrollTo').mockImplementation(() => {})
  history.replaceState(null, '', '#/admin/traffic-packs')
  const w = mount(ECloud, { global: { stubs: { EAdmin: true } } })
  try {
    expect(w.get('a[aria-current="page"]').attributes('href')).toBe('#/admin/traffic-packs')
    expect(w.get('[data-slot="breadcrumb"]').text()).toContain('交易管理流量包')
    history.replaceState(null, '', '#/admin/users/unknown/usage')
    window.dispatchEvent(new HashChangeEvent('hashchange'))
    await flushPromises()
    const crumbs = w.get('[data-slot="breadcrumb"]')
    expect(crumbs.text()).toContain('运营管理用户管理流量明细')
    expect(crumbs.get('a').attributes('href')).toBe('#/admin/users')
    expect(w.get('a[aria-current="page"]').attributes('href')).toBe('#/admin/users')
  } finally {
    w.unmount()
    history.replaceState(null, '', original)
    document.title = title
    scroll.mockRestore()
  }
})
