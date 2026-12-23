import { mount } from '@vue/test-utils'
import { h } from 'vue'
import { renderToString } from 'vue/server-renderer'
import { expect, it } from 'vitest'
import { EAIAttachment, EAICodeBlock, EAIConversation, EAIMessage, EAIPromptInput } from '../src/ai'

it('代码块保留纯文本、换行和复制操作', async () => {
  const html = await renderToString(h(EAICodeBlock, { code: '<b>text</b>\nnext', title: 'sample', lineNumbers: true }))
  expect(html).toContain('&lt;b&gt;text&lt;/b&gt;')
  expect(html).toContain('next')
  expect(html).toContain('复制代码')
  expect(html).toContain('sample')
})

it('滚动区保留两种角色、正文与操作，单条回复也可独立渲染', async () => {
  const reply = () => h(EAIMessage, { role: 'assistant' }, { default: () => '答复', actions: () => '复制' })
  const html = await renderToString(h(EAIConversation, { class: 'chat-box' }, () => [
    h(EAIMessage, { role: 'user' }, () => '问题'), reply(),
  ]))
  for (const part of ['chat-box', 'role="log"', 'data-align="end"', '问题', '答复', '复制'])
    expect(html).toContain(part)
  expect(await renderToString(reply())).toContain('data-variant="ghost"')
})

it('保留草稿，忽略空白、输入法确认与换行，生成中只允许停止', async () => {
  const wrapper = mount(EAIPromptInput, { props: { modelValue: '  ' }, slots: { tools: '工具', attachments: '附件' } })
  const input = wrapper.get('textarea')
  const button = wrapper.get('button')
  expect(wrapper.text()).toContain('工具')
  expect(wrapper.text()).toContain('附件')
  await input.trigger('keydown', { key: 'Enter' })
  await input.setValue('  问题  ')
  expect(wrapper.emitted('update:modelValue')?.[0]).toEqual(['  问题  '])
  await wrapper.setProps({ modelValue: '  问题  ' })
  for (const modifier of [{ shiftKey: true }, { isComposing: true }, { keyCode: 229 }])
    await input.trigger('keydown', { key: 'Enter', ...modifier })
  expect(wrapper.emitted('submit')).toBeUndefined()
  await input.trigger('keydown', { key: 'Enter' })
  await button.trigger('click')
  expect(wrapper.emitted('submit')).toEqual([['  问题  '], ['  问题  ']])
  await wrapper.setProps({ streaming: true })
  await input.trigger('keydown', { key: 'Enter' })
  await button.trigger('click')
  expect(wrapper.emitted('stop')).toHaveLength(1)
  await wrapper.setProps({ disabled: true })
  await button.trigger('click')
  expect(wrapper.emitted('stop')).toHaveLength(1)
  expect(wrapper.emitted('submit')).toHaveLength(2)
})

it('附件仅在提供移除回调时显示操作', async () => {
  const wrapper = mount(EAIAttachment, { props: { name: '记录.txt' } })
  expect(wrapper.text()).toContain('记录.txt')
  expect(wrapper.find('button').exists()).toBe(false)
  await wrapper.setProps({ onRemove: () => {} })
  await wrapper.get('button').trigger('click')
  expect(wrapper.emitted('remove')).toHaveLength(1)
})
