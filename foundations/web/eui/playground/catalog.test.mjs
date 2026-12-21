import assert from 'node:assert/strict'
import { test } from 'node:test'
import { groups, searchGroups } from './catalog.ts'

test('组件和系统使用唯一深链接，搜索保留分组并支持组件名', () => {
  const links = groups.flatMap(group => group.children.map(item => item.url))
  assert.equal(new Set(links).size, links.length)
  assert.deepEqual(links.filter(url => !url.startsWith('#/play/')), ['#/admin', '#/dashboard', '#/'])
  assert.deepEqual(searchGroups(' epagetable ').flatMap(group => group.children.map(item => item.url)), ['#/play/admin'])
  assert.equal(searchGroups('不存在的组件').length, 0)
  assert.deepEqual(searchGroups('技术组件')[0].children, groups[0].children)
  for (const name of ['ETooltip', 'EDropdown', 'EPopover', 'EFormDialog', 'EExpandableText', 'EEmpty']) {
    assert.equal(searchGroups(name)[0].children[0].url, '#/play/components/' + name)
  }
})
