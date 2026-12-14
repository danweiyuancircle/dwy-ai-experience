/** 只从安装的 tgz 公开入口消费，不允许源码 alias 掩盖导出或 Vue 实例问题。 */
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { createSSRApp, effectScope, h } from 'vue'
import { renderToString } from 'vue/server-renderer'
import { EConfigProvider, ECodeBlock, ETrace, EAttachment, EQuestionnaire, EFileTree } from '@dwydev/eui'
import { EAdminShell, createAdminShell } from '@dwydev/eadmin'
import { EPageTable, ERequestFeedback, ERecordCode, EAdvancedFilter, EBatchActionBar, EColumnSettings, EActivityLog, EWorkspaceSwitcher, EImportWizard } from '@dwydev/eadmin/components'
import { usePagedList } from '@dwydev/eadmin/composables'
import { usePagedList as compatibleList } from '@dwydev/eadmin/paged-list'
import { STATUS_TONE } from '@dwydev/eadmin/status/tone'

for (const component of [EAdminShell, ECodeBlock, ETrace, EAttachment, EQuestionnaire, EFileTree, EAdvancedFilter, EBatchActionBar, EColumnSettings, EActivityLog, EWorkspaceSwitcher, EImportWizard]) {
  assert.equal(typeof component, 'object')
}
assert.equal(createAdminShell({ title: 'Consumer', modules: [] }).shellProps.title, 'Consumer')
assert.equal(compatibleList, usePagedList)
assert.ok(STATUS_TONE)
assert.ok(readFileSync(new URL(import.meta.resolve('@dwydev/eadmin/style.css')), 'utf8').length > 0)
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
    h(EBatchActionBar, { modelValue: ['user'] }, () => h(ECodeBlock, { code: '<artifact>' })),
  ]),
}))
assert.ok(html.includes('Consumer row'))
assert.ok(html.includes('artifact-record'))
assert.ok(html.includes('&lt;artifact&gt;'))
assert.ok(html.includes('已选择 1 项'))
console.log('fresh eadmin tgz: root/subpaths + lifecycle + real EUI SSR passed')
