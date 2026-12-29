import { mount } from '@vue/test-utils'
import { createApp, h, nextTick } from 'vue'
import { expect, it, vi } from 'vitest'
import { ESheet, EDialog, EConfigProvider, EDatePicker, EAdminLayout, EButton, EDataTable } from '../src/core'
import { renderToString } from 'vue/server-renderer'

it('后台页头独立于正文滚动区，首行控件保留焦点环空间', async () => {
  const html = await renderToString(h(EAdminLayout, {
    title: 'EUI', home: '/', menu: [], active: '/', page: '组件目录',
  }, () => h('input', { type: 'search' })))
  expect(html).toContain('h-dvh')
  expect(html.match(/组件目录/g)).toHaveLength(1)
  expect(html).not.toContain('data-slot="admin-page-tools"')
  expect(html).toMatch(/<\/header>\s*<div data-slot="admin-layout-content" class="[^"]*overflow-y-auto/)
  expect(html).toMatch(/<div class="[^"]* h-full [^"]*pt-2[^"]*">(?:<!--.*?-->)*<input type="search"/)
})

it('后台可替换导航并扩展顶栏、对象标题和操作，不重复显示默认菜单和面包屑', async () => {
  const html = await renderToString(h(EAdminLayout, {
    title: '品牌', home: '/', active: '/usage', page: '默认页名',
    menu: [{ title: '默认菜单', url: '/usage' }],
  }, {
    sidebar: ({ active }) => h('button', '自选菜单' + active),
    breadcrumb: ({ page }) => h('strong', '当前位置' + page),
    logo: () => '图标', footer: () => '页脚', header: () => '通知', user: () => '账户',
    pageHeader: () => '对象名称', actions: () => '编辑', default: () => '正文',
  }))
  expect(html).not.toContain('默认菜单')
  expect(html.match(/默认页名/g)).toHaveLength(1)
  for (const label of ['自选菜单/usage', '当前位置默认页名', '图标', '页脚', '通知', '账户', '对象名称', '编辑', '正文'])
    expect(html).toContain(label)
})

it('详情页直接进入时展开并标记当前子菜单', async () => {
  const html = await renderToString(h(EAdminLayout, {
    title: 'Cloud', home: '/', active: '/orders', page: '订单',
    menu: [{ title: '账单', url: 'billing', children: [{ title: '订单', url: '/orders' }] }],
  }))
  expect(html).toContain('href="/orders"')
  expect(html).toContain('aria-current="page"')
  const current = html.match(/<a[^>]+aria-current="page"[^>]*>/)?.[0]
  expect(current).toContain('data-[active=true]:bg-sidebar-accent')
  expect(current).toContain('data-[active=true]:text-sidebar-accent-foreground')
  expect(current).not.toContain('data-[active=true]:bg-primary')
  expect(html.match(/<nav[^>]*data-slot="breadcrumb"[^>]*>[\s\S]*?<\/nav>/)?.[0]).toContain('账单')
  expect(html.match(/data-active="true"/g)).toHaveLength(1)
})

it('一级菜单也使用独立侧栏配色', async () => {
  const html = await renderToString(h(EAdminLayout, {
    title: 'Cloud', home: '/', active: '/usage', page: '用量统计',
    menu: [{ title: '用量统计', url: '/usage' }],
  }))
  const current = html.match(/<a[^>]+aria-current="page"[^>]*>/)?.[0]
  expect(current).toContain('data-[active=true]:bg-sidebar-accent')
  expect(current).not.toContain('data-[active=true]:bg-primary')
})

it('加载时禁用按钮，同时传递原有属性和事件', async () => {
  const onClick = vi.fn()
  const el = document.createElement('div')
  const app = createApp(EButton, { loading: true, onClick, 'aria-label': '保存' })
  app.mount(el)
  const button = el.querySelector('button')!
  expect(button.getAttribute('aria-label')).toBe('保存')
  button.click()
  expect(onClick).not.toHaveBeenCalled()
  app.unmount()
  const buttonApp = createApp(() => h(EButton, { onClick, variant: 'outline', size: 'sm' }, () => '继续'))
  buttonApp.mount(el)
  expect(el.textContent).toBe('继续')
  expect(el.querySelector('button')?.dataset.variant).toBe('outline')
  expect(el.querySelector('button')?.dataset.size).toBe('sm')
  el.querySelector('button')!.click()
  expect(onClick).toHaveBeenCalledOnce()
  buttonApp.unmount()
})

it('加载时阻止 asChild 链接跳转', () => {
  const el = document.createElement('div')
  const app = createApp(() => h(EButton, { asChild: true, loading: true }, () => h('a', { href: '#/admin' }, '管理')))
  app.mount(el)
  const event = new MouseEvent('click', { bubbles: true, cancelable: true })
  el.querySelector('a')!.dispatchEvent(event)
  expect(event.defaultPrevented).toBe(true)
  app.unmount()
})

it('翻页后搜索会回到第一页，支持自定义单元格和空结果', async () => {
  const el = document.createElement('div')
  const app = createApp(() => h(EDataTable, {
    columns: [{ key: 'name', label: '名称' }], rows: [{ name: 'Alpha' }, { name: 'Beta' }],
    searchable: true, pageSize: 1,
  }, { name: ({ value }: { value: string }) => '组 ' + value }))
  app.mount(el)
  el.querySelector<HTMLButtonElement>('[aria-label="下一页"]')!.click()
  await nextTick()
  expect(el.textContent).toContain('组 Beta')
  const input = el.querySelector('input')!
  for (const [query, result] of [['alpha', '组 Alpha'], ['none', '暂无数据']]) {
    input.value = query
    input.dispatchEvent(new Event('input'))
    await nextTick()
    expect(el.textContent).toContain(result)
  }
  app.unmount()
})

it('Blue 默认中文，切换英文及恢复中文不改业务提供的文案', async () => {
  const host = document.createElement('div')
  const app = createApp({
    data: () => ({ locale: undefined as string | undefined }),
    render() {
      return h(EConfigProvider, { locale: this.locale }, () => [
        h(EDataTable, { searchable: true, columns: [{ key: 'name', label: '姓名' }], rows: [] }),
        h(EDatePicker),
      ])
    },
  })
  const vm = app.mount(host) as unknown as { locale?: string }
  try {
    expect(host.textContent).toContain('暂无数据')
    vm.locale = 'en-US'
    await nextTick()
    expect(host.textContent).toContain('No data')
    expect(host.textContent).toContain('姓名')
    expect(host.querySelector('input[aria-label="Choose date"]')?.getAttribute('lang')).toBe('en-US')
    vm.locale = 'zh-CN'
    await nextTick()
    expect(host.querySelector('input[type=search]')?.getAttribute('placeholder')).toBe('搜索…')
  } finally { app.unmount() }
})

it.each([['EDialog', EDialog], ['ESheet', ESheet]] as const)('%s 关闭按钮只在焦点可见时显示焦点环', async (_, component) => {
  const dialog = mount(component, { props: { open: true, title: '日常交流', 'aria-describedby': undefined } })
  try {
    await nextTick()
    const close = document.querySelector('[role=dialog] button')!
    expect(close.classList).toContain('focus-visible:ring-2')
    expect(close.className).not.toMatch(/\bfocus:ring/)
  } finally { dialog.unmount() }
})

it('窄屏限制对话框宽度，底部抽屉长内容可滚动', async () => {
  const dialog = mount(EDialog, { props: { open: true, title: '编辑', maxWidth: '48rem' } })
  await nextTick()
  expect(document.querySelector('[data-slot=dialog-content]')?.classList.contains('w-[calc(100%-2rem)]')).toBe(true)
  dialog.unmount()
  const sheet = mount(ESheet, { props: { open: true, title: '详情', side: 'bottom', 'aria-describedby': undefined } })
  await nextTick()
  expect(document.querySelector('[data-slot=sheet-content]')?.classList.contains('overflow-y-auto')).toBe(true)
  sheet.unmount()
})

it('局部语言示例继承外层语言且只保留一个消息出口', async () => {
  const w = mount(EConfigProvider, {
    props: { locale: 'en-US' },
    slots: { default: () => h(EConfigProvider, {}, () => h(EDatePicker)) },
  })
  expect(w.get('input').attributes('lang')).toBe('en-US')
  expect(w.findAllComponents({ name: 'Toaster' })).toHaveLength(1)
  w.unmount()
})

it('手动展开其他组后，同组路由切换仍展开当前项并重置正文滚动', async () => {
  const layout = mount(EAdminLayout, { props: {
    title: 'Console', home: '/', active: '/a', page: '列表',
    menu: [
      { title: '运营', url: 'ops', children: [{ title: '教程', url: '/a', suffix: 'Tutorial' }, { title: '用户', url: '/b' }] },
      { title: '交易', url: 'trade', children: [{ title: '订单', url: '/orders' }] },
    ],
  } })
  expect(layout.get('a[href="/a"]').text()).toContain('Tutorial')
  expect(layout.get('a[href="/b"]').text()).toBe('用户')
  const body = layout.get('[data-slot="admin-layout-content"]').element
  body.scrollTop = 200
  const [ops, trade] = layout.findAll('[data-slot="collapsible"] button[aria-expanded]')
  await trade.trigger('click')
  expect(ops.attributes('aria-expanded')).toBe('false')
  await layout.setProps({ active: '/b' })
  expect(ops.attributes('aria-expanded')).toBe('true')
  expect(trade.attributes('aria-expanded')).toBe('false')
  expect(body.scrollTop).toBe(0)
  layout.unmount()
})
