import assert from 'node:assert/strict'
import { test } from 'node:test'
import { groups, searchGroups } from './catalog.ts'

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
  assert.equal(searchGroups('').length, 4)
  assert.deepEqual(searchGroups(' epagetable ').flatMap(group => group.children.map(item => item.url)), ['#/play/admin'])
  assert.equal(searchGroups('不存在的组件').length, 0)
  assert.deepEqual(groups.map(group => group.title), ['主题样式设计', '基础组件', 'AI 组件', '业务基础组件'])
  assert.deepEqual(groups[0].children.map(item => item.url), ['#/play/theme', '#/play/typography', '#/play/spacing'])
  assert.ok(groups[1].children.some(item => item.url === '#/play/components/EButton'))
  assert.ok(groups[1].children.some(item => item.url === '#/play/forms'))
  assert.equal(groups[3].children[0].url, '#/play/business/catalog')
  assert.equal(groups[3].children.length, 6)
  assert.ok(groups[3].children.some(item => item.url === '#/play/admin'))
  assert.deepEqual(searchGroups('主题样式设计')[0].children, groups[0].children)
  for (const name of ['ETooltip', 'EDropdown', 'EPopover', 'EFormDialog', 'EExpandableText', 'EEmpty']) {
    assert.equal(searchGroups(name)[0].children[0].url, '#/play/components/' + name)
  }
})
