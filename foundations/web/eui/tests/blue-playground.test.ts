import { flushPromises, mount } from '@vue/test-utils'
import ECloud from '../cloud/ECloud.vue'
import EAdmin from '../cloud/admin/EAdmin.vue'
import { expect, it, vi } from 'vitest'
import * as blue from '../src/core'
import { shapes } from '../playground/preview/shapes'
import { entries } from '../playground/preview/library'
import ESample from '../playground/preview/ESample.vue'
import { groups, searchGroups } from '../playground/catalog'

it('组件侧栏使用真实导出名，概览没有后缀', () => {
  const links = groups.flatMap(group => group.children)
  for (const entry of entries) {
    const link = links.find(item => item.url === '#/play/components/' + entry.name)
    expect(link).toMatchObject({ title: entry.label, suffix: entry.name })
  }
  expect(links.find(item => item.url === '#/play/components')?.suffix).toBeUndefined()
})

it('配置中心和公告管理分别定位到独立业务场景', () => {
  const matches = (name: string) => searchGroups(name).flatMap(group => group.children.map(item => item.url))
  expect(matches('EAnnouncementManager')).toEqual(['#/play/announcements'])
  expect(matches('EConfigCenterPage')).toEqual(['#/play/management'])
})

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

it('全站流量只显示一个口径下拉，切换口径保留关键词并更新数据列', async () => {
  const view = mount(EAdmin, { props: { path: '/admin/traffic', title: '全站流量' } })
  try {
    const picker = view.get('[role="combobox"][aria-label="统计口径"]')
    expect(picker.text()).toContain('出站流量')
    expect(view.find('[role="group"][aria-label="统计口径"]').exists()).toBe(false)
    await view.get('input[type="search"]').setValue('lin')
    view.findAllComponents(blue.ESelect).find(select => select.props('modelValue') === 'out')!.vm.$emit('update:modelValue', 'quota')
    await flushPromises()
    expect(picker.text()).toContain('配额用量')
    expect(view.get('thead').text()).toContain('实扣')
    expect(view.get<HTMLInputElement>('input[type="search"]').element.value).toBe('lin')
  } finally { view.unmount() }
})
