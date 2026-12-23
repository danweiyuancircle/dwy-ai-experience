import { mount } from '@vue/test-utils'
import { expect, it } from 'vitest'
import Interaction from '../playground/ai/Interaction.vue'
import {
  EAIConfirmation, EAIContext, EAIInlineCitation, EAIModelSelector, EAISources, EAISuggestion,
} from '../src/ai/interaction'

const source = { url: 'https://vuejs.org/', title: 'Vue' }

it('示例按组件名切换，确认后允许重新演示', async () => {
  const view = mount(Interaction, { props: { name: 'EAIConfirmation' } })
  await view.findAll('button')[1]!.trigger('click')
  expect(view.text()).toContain('已允许')
  await view.get('button').trigger('click')
  expect(view.text()).toContain('允许读取迭代记录')
  await view.setProps({ name: 'EAISuggestion' })
  await view.get('button').trigger('click')
  expect(view.get('[role="status"]').text()).toContain('总结本周进展')
})

it('模型和推理强度各自受控', async () => {
  const view = mount(EAIModelSelector, { props: {
    models: [{ label: '模型 A', value: 'a' }], modelValue: 'a',
    efforts: [{ label: '中', value: 'medium' }], effort: 'medium',
  } })
  expect(view.text()).toContain('模型 A')
  expect(view.text()).toContain('中')
  await view.setProps({ efforts: [] })
  expect(view.findAll('button')).toHaveLength(1)
})

it('引用可折叠，来源只允许 HTTP(S)', async () => {
  const view = mount(EAISources, { props: { sources: [source, { title: '无效', url: 'javascript:alert(1)' }] } })
  expect(view.findAll('a[href]')).toHaveLength(1)
  expect(view.get('a').attributes('href')).toBe(source.url)
  await view.get('button').trigger('click')
  expect(view.get('button').attributes('aria-expanded')).toBe('false')
  const citation = mount(EAIInlineCitation, { props: { source } })
  expect(citation.text()).toContain('vuejs.org')
})

it('上下文窗口用量有上限，不产生无效百分比', () => {
  for (const [used, limit, label] of [[3, 4, '75%'], [6, 4, '100%'], [0, 0, '—']] as const) {
    expect(mount(EAIContext, { props: { used, limit } }).text()).toContain(label)
  }
})

it('授权与拒绝仅发出选择，禁用后不能重复操作', async () => {
  const view = mount(EAIConfirmation, { props: { title: '运行脚本？' } })
  const [deny, approve] = view.findAll('button')
  await deny!.trigger('click')
  await approve!.trigger('click')
  await view.setProps({ disabled: true })
  await approve!.trigger('click')
  expect(view.emitted('decide')).toEqual([[false], [true]])
})

it('推荐问题原样传递，不提交外层表单', async () => {
  const view = mount(EAISuggestion, { props: { prompt: '列出计划' } })
  expect(view.get('button').attributes('type')).toBe('button')
  await view.get('button').trigger('click')
  expect(view.emitted('select')).toEqual([['列出计划']])
})
