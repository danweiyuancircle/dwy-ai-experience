import { mount } from '@vue/test-utils'
import { expect, it } from 'vitest'
import { EAICheckpoint, EAIFileTree, EAIStackTrace, EAITerminal, EAITestResults, EAITool } from '../src/ai/developer'

it('终端动态展示纯文本输出，非零退出码标记失败', async () => {
  const view = mount(EAITerminal, { props: { command: 'pnpm test', output: 'start' } })
  expect(view.get('[data-slot="trace-line"]').attributes('data-status')).toBe('running')
  await view.get('button').trigger('click')
  await view.setProps({ output: '<script>error</script>', exitCode: 1 })
  expect(view.get('code').text()).toBe('<script>error</script>')
  expect(view.find('script').exists()).toBe(false)
  expect(view.get('[data-slot="trace-line"]').attributes('data-status')).toBe('error')
})

it('工具调用展示输入与输出，拒绝时不显示执行结果', async () => {
  const view = mount(EAITool, { props: { name: 'read', input: 'a', output: 'b', status: 'done' } })
  await view.get('button').trigger('click')
  expect(view.findAll('code').map(node => node.text())).toEqual(['a', 'b'])
  await view.setProps({ status: 'denied' })
  expect(view.find('code').exists()).toBe(false)
  expect(view.text()).toContain('已拒绝')
})

it('展开错误可查看完整调用栈', async () => {
  const view = mount(EAIStackTrace, { props: { error: 'TypeError', frames: ['App.vue:12', 'main.ts:9'] } })
  await view.get('button').trigger('click')
  expect(view.text()).toContain('App.vue:12')
  expect(view.text()).toContain('main.ts:9')
})

it('测试按套件统计，并展示失败详情', async () => {
  const view = mount(EAITestResults, { props: { suites: [{ name: 'panel', tests: [
    { name: '加载' }, { name: '提交', error: '未收到响应' },
  ] }] } })
  expect(view.text()).toContain('2 项测试，1 项失败')
  await view.get('button').trigger('click')
  await view.get('button[aria-expanded="false"]').trigger('click')
  expect(view.text()).toContain('未收到响应')
})

it('目录支持折叠和深层路径选择', async () => {
  const path = 'src/App.vue'
  const view = mount(EAIFileTree, { props: { nodes: [
    { name: 'src', path: 'src', children: [{ name: 'App.vue', path }] },
  ], selected: path } })
  await view.get('[aria-current="true"]').trigger('click')
  expect(view.emitted('select')).toEqual([[path]])
  await view.get('button').trigger('click')
  expect(view.get('button').attributes('aria-expanded')).toBe('false')
})

it('恢复操作由宿主接收并可禁用', async () => {
  const view = mount(EAICheckpoint, { props: { label: '第一版' } })
  await view.get('button').trigger('click')
  await view.setProps({ disabled: true })
  await view.get('button').trigger('click')
  expect(view.emitted('restore')).toHaveLength(1)
})
