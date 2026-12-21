import { nextTick } from 'vue'
import { expect, it } from 'vitest'
import metadata from '../package.json'
import * as ui from '../src'
import { useMessage as blueUseMessage, useMessageBox as blueUseMessageBox } from '../src/blue/feedback'

it('根入口使用 blue 实现，blue 不再作为别名入口', () => {
  for (const name of ['kit', 'admin', 'auth', 'payment']) {
    expect(metadata.exports).toHaveProperty(['./' + name])
  }
  expect(metadata.exports).not.toHaveProperty('./blue')
  expect(metadata.exports).not.toHaveProperty('./blue/theme')
  expect(ui).toHaveProperty('EDataTable')
  expect(ui).toHaveProperty('EPanel')
  expect(ui.useMessage).toBe(blueUseMessage)
  expect(ui.useMessageBox).toBe(blueUseMessageBox)
})

it('根入口 useMessageBox 渲染 Blue AlertDialog 模态框并正确清理', async () => {
  const pending = ui.useMessageBox().confirm('确定清空流量？', '清空流量')
  await nextTick()
  await nextTick()
  expect(document.querySelector('[data-slot="alert-dialog-overlay"]')).not.toBeNull()
  expect(document.querySelector('[data-slot="alert-dialog-content"]')).not.toBeNull()
  document.querySelector<HTMLButtonElement>('.eui-msgbox-confirm')!.click()
  expect(await pending).toBe('confirm')
  expect(document.querySelector('[data-slot="alert-dialog-content"]')).toBeNull()
})
