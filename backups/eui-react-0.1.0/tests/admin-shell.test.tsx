import { expect, it } from 'vitest'
import { renderToStaticMarkup } from 'react-dom/server'
import { EAdminShell, EAdminPage } from '../src/admin/shell'
import * as root from '../src'

it('后台保持独立入口，受控选中项、分组和页面内容可服务端渲染', () => {
  expect(root).not.toHaveProperty('EAdminShell')
  const html = renderToStaticMarkup(<EAdminShell brand="站点" title="用户" activeKey="users"
    groups={[{label: '管理', items: [{key:'users', label:'用户', href:'#users'}, {key:'orders', label:'订单', href:'#orders'}]}]}>
    <EAdminPage title="成员列表">内容</EAdminPage>
  </EAdminShell>)
  expect(html).toContain('data-variant="inset"')
  expect(html).toContain('data-slot="admin-content"')
  expect(html).toContain('h-dvh')
  expect(html).toContain('管理')
  expect(html).toContain('成员列表')
  expect(html).toContain('href="#orders"')
  expect(html.match(/aria-current="page"/g)).toHaveLength(1)
})

it('Sidebar-07 展开当前分组，保留图标折叠轨道和真实子链接',()=>{
  const html=renderToStaticMarkup(<EAdminShell layout="sidebar-07" brand="站点" title="成员" activeKey="users"
    groups={[{items:[{key:'team',label:'团队',children:[{key:'users',label:'成员',href:'/users'}]}]}]}>
    内容
  </EAdminShell>)
  expect(html).toContain('data-variant="sidebar"')
  expect(html).toContain('data-sidebar="rail"')
  expect(html.indexOf('data-slot="admin-content"')).toBeGreaterThan(html.indexOf('</header>'))
  expect(html).toContain('data-sidebar="menu-sub"')
  expect(html).toContain('href="/users"')
  expect(html.match(/aria-current="page"/g)).toHaveLength(1)
})
