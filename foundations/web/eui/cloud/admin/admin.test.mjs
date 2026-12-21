import { test } from 'node:test'
import assert from 'node:assert/strict'
import { adminMenu, tables, dailyActivity, adminDetail } from './menu.ts'

const pages = adminMenu.flatMap(group => group.children)
test('管理员分组与业务路由一致，叶子路径不重复', () => {
  assert.deepEqual(adminMenu.map(group => group.title), ['运营管理', '交易管理', '系统管理'])
  assert.deepEqual(adminMenu.map(group => group.children.map(child => child.title)), [
    ['数据概览', '全站流量', '用户管理', '公告', '实战教程'],
    ['支付查询', '开票申请', '流量包'],
    ['配置中心', '因子管理', '因子运营', '缓存清理'],
  ])
  assert.equal(new Set(pages.map(item => item.url)).size, 12)
  assert.equal(new Set(adminMenu.map(item => item.url)).size, 3)
  for (const { url } of pages) {
    if (!['/admin', '/admin/announcements', '/admin/system-config', '/admin/traffic-packs'].includes(url)) assert.ok(tables[url], url)
  }
  for (const { columns, rows } of Object.values(tables)) {
    for (const row of rows) for (const { key } of columns) assert.ok(key in row, key)
  }
})
test('管理列表能定位售后、用量、分组成员和发票', () => {
  assert.ok(pages.some(item => item.url === '/admin/invoices'))
  const user = tables['/admin/users'].rows[0]
  assert.equal(adminDetail('/admin/users/' + user.id)?.title, '售后明细')
  assert.equal(adminDetail('/admin/users/' + user.id + '/usage')?.row, user)
  assert.equal(adminDetail('/admin/users/unknown')?.row, undefined)
  assert.equal(adminDetail('/admin/factor-groups/1')?.title, '分配因子')
  assert.equal(adminDetail('/admin/factor-groups/catalog'), undefined)
})
test('日活记录覆盖 90 天，日期不重复', () => {
  assert.equal(new Set(dailyActivity.rows.map(row => row.date)).size, 90)
})
