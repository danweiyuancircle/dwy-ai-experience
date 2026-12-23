import { mount } from '@vue/test-utils'
import { expect, it } from 'vitest'
import {
  EAIChainOfThought, EAIPlan, EAIQueue, EAIReasoning, EAISubagent, EAITask,
  type EAIProgressStep,
} from '../src/ai/progress'

const steps: EAIProgressStep[] = [
  { title: '整理资料', status: 'done' },
  { title: '校对', status: 'running' },
  { title: '导出', status: 'pending' },
]

it('计划随步骤更新已完成数量，失败步骤不计为完成', async () => {
  const wrapper = mount(EAIPlan, { props: { title: '计划', steps } })
  expect(wrapper.get('button').text()).toContain('1/3')
  expect(wrapper.text()).toContain('校对')
  await wrapper.setProps({ steps: [{ title: '导出', status: 'error' }] })
  expect(wrapper.text()).toContain('0/1')
  expect(wrapper.find('[data-status="error"]').exists()).toBe(true)
})

it('队列将已完成项单独折叠', async () => {
  const wrapper = mount(EAIQueue, { props: { steps } })
  expect(wrapper.text()).toContain('校对')
  expect(wrapper.text()).not.toContain('整理资料')
  await wrapper.findAll('button')[1]!.trigger('click')
  expect(wrapper.text()).toContain('整理资料')
})

it('推理摘要在流式更新中保留用户选择', async () => {
  const wrapper = mount(EAIReasoning, { props: { streaming: true }, slots: { default: '公开摘要' } })
  expect(wrapper.text()).toContain('公开摘要')
  await wrapper.get('button').trigger('click')
  await wrapper.setProps({ streaming: false })
  expect(wrapper.get('button').attributes('aria-expanded')).toBe('false')
})

it('过程摘要展开后可查看工具详情', async () => {
  const wrapper = mount(EAIChainOfThought, { props: { title: '整理完成', steps: [{ ...steps[0]!, detail: '两篇文档' }] } })
  await wrapper.get('button').trigger('click')
  await wrapper.findAll('button')[1]!.trigger('click')
  expect(wrapper.text()).toContain('两篇文档')
})

it('任务状态和子代理结果由调用方提供', async () => {
  const task = mount(EAITask, { props: { title: '审核', status: 'error', steps } })
  expect(task.get('button').find('[data-status="error"]').exists()).toBe(true)
  const agent = mount(EAISubagent, { props: { title: '校对员', status: 'done', steps }, slots: { default: '完成校对' } })
  await agent.get('button').trigger('click')
  expect(agent.text()).toContain('完成校对')
})
