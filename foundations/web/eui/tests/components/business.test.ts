import { flushPromises, mount } from '@vue/test-utils'
import { expect, it } from 'vitest'
import { ECodeBlock } from '../../src/components/code-block'
import { ETrace } from '../../src/components/trace'
import { EAttachment } from '../../src/components/attachment'
import { EQuestionnaire } from '../../src/components/questionnaire'
import { EFileTree } from '../../src/components/file-tree'
import { mockInsecureClipboard, restoreClipboard } from '../helpers/mock-clipboard'

it('日志按纯文本显示，保留换行和行标记', () => {
  const w = mount(ECodeBlock, { props: { code: '<img>\nerror', highlight: [2] } })
  expect(w.find('img').exists()).toBe(false)
  expect(w.get('mark').text()).toBe('error')
  expect(w.get('code').element.textContent).toBe('<img>\nerror')
})

it.each([
  [true, '已复制'],
  [false, '无法复制，请手动选择文本'],
])('没有 Clipboard API 时复制原文并反馈结果（允许：%s）', async (allowed, feedback) => {
  const setData = mockInsecureClipboard(allowed)
  const w = mount(ECodeBlock, { props: { code: 'a\n  b' } })
  await w.get('[aria-label="复制原文"]').trigger('click')
  await flushPromises()
  restoreClipboard()
  expect(w.get('[role="status"]').text()).toBe(feedback)
  expect(setData.mock.calls).toEqual(allowed ? [['text/plain', 'a\n  b']] : [])
})

it('追加执行结果并展开详情', async () => {
  const w = mount(ETrace, { props: { items: [] } })
  await w.setProps({ items: [{ id: '1', title: '导入', status: 'error', detail: '第 3 行' }] })
  expect(w.get('details').text()).toContain('第 3 行')
})

it('附件删除只通知宿主', async () => {
  const file = { uid: '1', name: 'a.csv', status: 'success' as const }
  const w = mount(EAttachment, { props: { files: [file], removable: true } })
  await w.get('button').trigger('click')
  expect(w.emitted('remove')?.[0]).toEqual([file])
})

it('问卷修改单题保留已有答案', async () => {
  const w = mount(EQuestionnaire, { props: { questions: [{ key: 'a', label: '姓名' }], modelValue: { b: '1' } } })
  await w.get('input').setValue('李')
  expect(w.emitted('update:modelValue')?.[0]).toEqual([{ a: '李', b: '1' }])
})

it('目录展开与文件选择分离', async () => {
  const w = mount(EFileTree, { props: { data: [{ key: 'dir', label: '目录', children: [{ key: 'a', label: '文件' }] }] } })
  await w.get('button').trigger('click')
  expect(w.emitted('update:modelValue')?.[0]).toEqual(['a'])
})
