import { DOMWrapper, flushPromises, mount } from '@vue/test-utils'
import { expect, it } from 'vitest'
import { h } from 'vue'
import { EConfigProvider } from '../src/core'
import { EPagination, ERequestFeedback } from '../src/admin/blocks'
import { EChartCard, EDataOverview, EListToolbar, EPageTable, ERecordPreview, ERecordSearch, EStatusBadge, STATUS_TONE } from '../src/admin/blocks'

it('切换语言时分页、搜索与重试跟随翻译，宿主内容保持不变', async () => {
  const w = mount(EConfigProvider, {
    slots: { default: () => [
      h(EPagination, { total: 12, pageSize: 10, showTotal: true }),
      h(ERecordSearch, { modelValue: '', placeholder: '姓名', maxlength: 12 }),
      h(ERequestFeedback, { error: '业务错误' }),
    ] },
  })
  expect(w.text()).toContain('共 12 条')
  await w.setProps({ locale: 'en-US' })
  expect(w.text()).toContain('12 items')
  expect(w.text()).toContain('Search')
  expect(w.text()).toContain('Retry')
  expect(w.text()).toContain('业务错误')
  expect(w.get('input').attributes('placeholder')).toBe('姓名')
  await w.setProps({ locale: 'zh-CN' })
  expect(w.text()).toContain('重新加载')
  w.unmount()
})

it('窄容器分页保留当前页和翻页按钮，收起相邻页码', async () => {
  const w = mount(EPagination, { props: { total: 200, pageSize: 10, modelValue: 10, pageSizes: [10, 20], showSizeChanger: true } })
  expect(w.get('[data-slot=pagination-wrapper]').classes()).toEqual(expect.arrayContaining(['max-w-full', '@container', 'shrink-0']))
  for (const page of [9, 11]) {
    expect(w.get(`[aria-label="第 ${page} 页"]`).classes()).toContain('@max-[26rem]:hidden')
  }
  expect(w.get('[aria-current=page]').classes()).not.toContain('@max-[26rem]:hidden')
  await w.get('[data-slot=pagination-next]').trigger('click')
  expect(w.emitted('update:modelValue')).toEqual([[11]])
  w.unmount()
})

it('四项汇总宽屏四列，图表卡保留说明、筛选和内容', () => {
  const metrics = ['活跃用户', '请求', '失败', '实扣'].map(title => ({ title, value: 0 }))
  const page = mount(EDataOverview, { props: { sections: [{ title: '配额', columns: 4, metrics }] } })
  expect(page.get('[data-card-grid]').classes()).toContain('@min-[56rem]:grid-cols-4')
  expect(page.findAll('[data-slot=card]')).toHaveLength(4)
  const chart = mount(EChartCard, {
    props: { title: '流量', description: '每日用量' }, slots: { extra: '本周', default: '图表' },
  })
  expect(chart.get('[data-slot=card-description]').text()).toBe('每日用量')
  expect(chart.get('[data-slot=card-action]').text()).toBe('本周')
  expect(chart.get('[data-slot=card-content]').text()).toBe('图表')
})

it('记录速览展示零值与业务操作，关闭时通知列表', async () => {
  const w = mount(ERecordPreview, {
    props: { open: true, title: '用户速览', fields: [{ label: '用量', value: 0 }] },
    slots: { actions: '<button>完整档案</button>' },
    attachTo: document.body,
  })
  try {
    await flushPromises()
    const body = new DOMWrapper(document.body)
    expect(body.get('dd').text()).toBe('0')
    expect(body.text()).toContain('完整档案')
    await body.get('[data-slot="sheet-content"] > button').trigger('click')
    expect(w.emitted('update:open')).toEqual([[false]])
  } finally {
    w.unmount()
  }
})

it('页表按列发送排序，选择保留其它页，业务按钮不触发行点击', async () => {
  const w = mount(EPageTable, {
    props: { mobileLayout: 'stack', columns: [{ key: 'name', title: '账号', sortable: true }], data: [{ id: 1, name: '甲' }], selectedKeys: [2], selectable: true },
    slots: { 'cell-name': '<button>查看</button>' },
  })
  expect(w.get('thead').text()).toContain('全选')
  expect(w.get('thead th:last-child').classes()).not.toContain('max-sm:sr-only')
  await w.get('thead th:last-child button').trigger('click')
  expect(w.emitted('sort')).toEqual([['name', 'asc']])
  await w.get('thead [role=checkbox]').trigger('click')
  expect(w.emitted('update:selectedKeys')).toEqual([[[2, 1]]])
  await w.get('tbody td:last-child button').trigger('click')
  expect(w.emitted('row-click')).toBeUndefined()
  await w.get('tbody tr').trigger('click')
  expect(w.emitted('row-click')?.[0]?.[1]).toBe(0)
})
it('从详情返回后排序图标与服务端排序一致', async () => {
  const w = mount(EPageTable, { props: {
    columns: [{ key: 'name', title: '账号', sortable: true }], data: [{ name: '甲' }],
    sortState: { key: 'name', order: 'desc' },
  } })
  expect(w.get('th').attributes('aria-sort')).toBe('descending')
  await w.get('th button').trigger('click')
  expect(w.emitted('sort')).toEqual([['name', null]])
  w.unmount()
})
it('记录搜索跳过输入法确认，清空时重新查询', async () => {
  const w = mount(ERecordSearch, { props: { modelValue: 'a', maxlength: 10, placeholder: '搜索' } })
  await w.get('input').trigger('keydown', { key: 'Enter', isComposing: true })
  expect(w.emitted('search')).toBeUndefined()
  await w.get('input').setValue('')
  expect(w.emitted('search')).toHaveLength(1)
})
it('状态颜色与业务文案独立', () => {
  const w = mount(EStatusBadge, { props: { label: '可用', tone: 'active' } })
  expect(w.text()).toBe('可用')
  expect(w.attributes('class')).toContain(STATUS_TONE.active)
})

it('长文本可省略并保留完整值，分页独立于可滚动表身', async () => {
  const email = 'long-account'.repeat(10) + '@example.test'
  const w = mount(EPageTable, {
    props: { columns: [{ key: 'email', title: '邮箱', width: 180 }], data: [{ id: 1, email }], tableClass: 'table-fixed', total: 100 },
  })
  expect(w.get('td .truncate').text()).toBe(email)
  const body = w.get('.paged-table-body')
  expect(body.classes()).toContain('overflow-hidden')
  expect(body.find('[data-slot=pagination-wrapper]').exists()).toBe(false)
  expect(w.get('[aria-current=page]').classes()).toContain('bg-primary')
  const viewport = body.get('[data-slot=table-container]').element
  viewport.scrollTop = 300
  await w.setProps({ page: 2 })
  expect(viewport.scrollTop).toBe(0)
  w.unmount()
})

it('内置和扩展筛选都在关键词与查询按钮之前', async () => {
  const view = mount(EListToolbar, {
    props: { modelValue: '', maxlength: 64, placeholder: '搜索账号', options: [{ label: '正常', value: 1 }] },
    slots: { filters: () => h('button', '更多筛选') },
  })
  const controls = view.findAll('[role="combobox"], input[type="search"], button:not([role])')
  expect(controls.map(c => c.attributes('aria-label') || c.text())).toEqual(['筛选条件', '更多筛选', '搜索账号', '查询'])
  await controls[2].trigger('keydown', { key: 'Enter' })
  await controls[3].trigger('click')
  expect(view.emitted('search')).toHaveLength(2)
  view.unmount()
})
