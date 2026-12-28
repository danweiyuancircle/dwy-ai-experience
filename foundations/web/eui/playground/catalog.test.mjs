import assert from 'node:assert/strict'
import { test } from 'node:test'
import { exampleUrl, groups, pageTemplates, searchGroups } from './catalog.ts'

test('官方 21 种 AI 组合、附件、代码块各有独立示例，保留综合对话入口', () => {
  const ai = groups.find(group => group.url === 'ai')
  assert.deepEqual(ai.children.slice(0, 2).map(item => item.url), ['#/play/ai/catalog', '#/play/ai'])
  const names = 'Conversation Message PromptInput Attachment CodeBlock ModelSelector Sources InlineCitation Context Confirmation Suggestion ChainOfThought Plan Queue Task Subagent Reasoning Terminal FileTree StackTrace TestResults Tool Checkpoint'
  for (const suffix of names.split(' ')) {
    const name = 'EAI' + suffix
    assert.deepEqual(searchGroups(name).flatMap(group => group.children.map(item => item.url)), ['#/play/ai/' + name])
  }
})

test('组件和系统使用唯一深链接，搜索保留分组并支持组件名', () => {
  const links = groups.flatMap(group => group.children.map(item => item.url))
  assert.equal(new Set(links).size, links.length)
  assert.ok(links.every(url => url.startsWith('#/play/')))
  assert.deepEqual(searchGroups('系统演示').flatMap(group => group.children.map(item => item.url)), ['#/admin', '#/dashboard', '#/'])
  assert.equal(searchGroups('').length, groups.length)
  assert.deepEqual(searchGroups(' epagetable ').flatMap(group => group.children.map(item => item.url)), ['#/play/admin'])
  assert.equal(searchGroups('不存在的组件').length, 0)
  for (const title of ['主题样式设计', '基础组件', 'AI 组件', '业务基础组件', '工具库', '图表与动效', '后台模板', '扩展组件']) {
    assert.ok(groups.some(group => group.title === title), title)
  }
  assert.equal(groups.some(group => group.url === 'landing'), false)
  assert.deepEqual(groups[0].children.map(item => item.url), ['#/play/theme', '#/play/typography', '#/play/spacing'])
  assert.ok(groups[1].children.some(item => item.url === '#/play/components/EButton'))
  assert.ok(groups[1].children.some(item => item.url === '#/play/forms'))
  assert.equal(groups[3].children[0].url, '#/play/business/catalog')
  assert.equal(groups[3].children.filter(item => !item.url.startsWith('#/play/templates/')).length, 7)
  assert.ok(groups[3].children.some(item => item.url === '#/play/admin'))
  assert.deepEqual(searchGroups('主题样式设计')[0].children, groups[0].children)
  for (const name of ['ETooltip', 'EDropdown', 'EPopover', 'EFormDialog', 'EExpandableText', 'EEmpty']) {
    assert.equal(searchGroups(name)[0].children[0].url, '#/play/components/' + name)
  }
})

test('六类后台模板可单独定位', () => {
  assert.deepEqual(pageTemplates.map(item => item.title), ['标准列表', '统计明细', '网格列表', '数据概览', '对象详情', '设置表单'])
  assert.deepEqual(searchGroups('页面模板').flatMap(group => group.children.map(item => item.url)),
    ['list', 'report', 'grid', 'overview', 'detail', 'settings'].map(name => '#/play/templates/' + name))
  for (const item of pageTemplates) assert.equal(typeof item.load, 'function')
})

test('所有按需示例均可读取源码，公开入口同名组件只关联对应实现', () => {
  for (const item of groups.flatMap(group => group.children)) {
    if (item.load) assert.equal(typeof item.source, 'function', item.url)
  }
  assert.equal(exampleUrl('@dwydev/eui/admin/config', 'EConfigCenterPage'), undefined)
  assert.equal(exampleUrl('@dwydev/eui/management', 'EConfigCenterPage'), '#/play/management')
  assert.equal(exampleUrl('@dwydev/eui/admin/components', 'EPageTable'), '#/play/templates/list')
})

test('后台框架、路由页头与管理员登录有可访问的示例', () => {
  for (const name of ['EAdminShell', 'EAdminBreadcrumb', 'EAdminPageHero', 'EAdminPageHeader']) {
    assert.equal(exampleUrl('@dwydev/eui/admin', name), '#/play/extra/shell')
  }
  assert.equal(exampleUrl('@dwydev/eui/auth', 'EAdminLogin'), '#/play/extra/shell')
})
