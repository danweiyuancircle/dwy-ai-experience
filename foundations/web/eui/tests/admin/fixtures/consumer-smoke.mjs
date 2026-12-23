/** 只从安装的 tgz 公开入口消费，不允许源码 alias 掩盖导出或 Vue 实例问题。 */
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { createSSRApp, effectScope, h } from 'vue'
import { renderToString } from 'vue/server-renderer'
import { EConfigProvider, EButton, EToggle } from '@dwydev/eui'
import * as ai from '@dwydev/eui/ai'
import { EConfigCenterPage } from '@dwydev/eui/management'
import { EAdminPageHeader } from '@dwydev/eui/shell'
import { EAccountLogin } from '@dwydev/eui/auth/account'
import { EAdminShell, createAdminShell } from '@dwydev/eui/admin'
import { EPageTable, ERequestFeedback, ERecordCode, EAdvancedFilter, EBatchActionBar, EColumnSettings, EActivityLog, EWorkspaceSwitcher, EImportWizard } from '@dwydev/eui/admin/components'
import { usePagedList } from '@dwydev/eui/admin/composables'
import { STATUS_TONE } from '@dwydev/eui/admin/status/tone'

for (const component of [EAdminShell, EButton, EToggle, EConfigCenterPage, EAdminPageHeader, EAccountLogin, EAdvancedFilter, EBatchActionBar, EColumnSettings, EActivityLog, EWorkspaceSwitcher, EImportWizard]) {
  assert.equal(typeof component, 'object')
}
assert.equal(createAdminShell({ title: 'Consumer', modules: [] }).shellProps.title, 'Consumer')
assert.ok(STATUS_TONE)
assert.ok(readFileSync(new URL(import.meta.resolve('@dwydev/eui/theme')), 'utf8').length > 0)
const scope = effectScope()
let finish
const list = scope.run(() => usePagedList({
  fetcher: () => new Promise(resolve => { finish = resolve }),
}))
const pending = list.load()
scope.stop()
finish({ items: ['late'], total: 1 })
await pending
assert.deepEqual(list.items.value, [])
assert.equal(list.loading.value, false)
assert.equal(list.error.value, null)
assert.equal(typeof list.reset, 'function')
assert.equal(typeof list.invalidate, 'function')

const html = await renderToString(createSSRApp({
  render: () => h(EConfigProvider, () => [
    h(EPageTable, { columns: [{ key: 'name', title: 'Name' }], data: [{ name: 'Consumer row' }], rowKey: 'name' }),
    h(ERequestFeedback, { error: 'unavailable' }),
    h(ERecordCode, { text: 'artifact-record' }),
    h(EBatchActionBar, { modelValue: ['user'] }, () => h(EButton, () => '<artifact>')),
  ]),
}))
assert.ok(html.includes('Consumer row'))
assert.ok(html.includes('artifact-record'))
assert.ok(html.includes('&lt;artifact&gt;'))
assert.ok(html.includes('已选择 1 项'))
assert.equal(Object.keys(ai).length, 23)
assert.match(await renderToString(h(ai.EAIMessage, { role: 'assistant' }, () => 'AI 回复')), /AI 回复/)
console.log('fresh EUI tgz: root/subpaths + lifecycle + real EUI SSR passed')
