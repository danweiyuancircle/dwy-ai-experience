/** 只从安装的 tgz 公开入口消费，不允许源码 alias 掩盖导出或 Vue 实例问题。 */
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { createSSRApp, effectScope, h } from 'vue'
import { renderToString } from 'vue/server-renderer'
import { EAccountMenu, EAdminLayout, EConfigProvider, EButton, EToggle } from '@dwydev/eui'
import * as ai from '@dwydev/eui/ai'
import { EConfigCenterPage } from '@dwydev/eui/management'
import { EAdminPageHeader } from '@dwydev/eui/shell'
import { EAccountLogin } from '@dwydev/eui/auth/account'
import { EAdminShell, createAdminShell } from '@dwydev/eui/admin'
import { EDataOverview, EPageTable, ERequestFeedback, ERecordActions, ERecordCode, EAdvancedFilter, EBatchActionBar, EColumnSettings, EActivityLog, EWorkspaceSwitcher, EImportWizard } from '@dwydev/eui/admin/components'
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
    h(ERecordActions, null, ({ button }) => h(EButton, button, () => 'artifact-action')),
    h(EBatchActionBar, { modelValue: ['user'] }, () => h(EButton, () => '<artifact>')),
  ]),
}))
assert.ok(html.includes('Consumer row'))
assert.ok(html.includes('artifact-record'))
assert.ok(html.includes('artifact-action'))
assert.ok(html.includes('&lt;artifact&gt;'))
assert.ok(html.includes('已选择 1 项'))
assert.equal(Object.keys(ai).length, 23)
const overview = await renderToString(h(EDataOverview, {
  metrics: [{ title: 'Usage', value: '128 MB', progress: 12.5, details: [{ title: 'Remaining', value: '896 MB' }] }],
  links: [{ title: 'Keys', description: 'Manage keys', to: '#/keys' }],
}))
assert.match(overview, /896 MB/)
assert.match(overview, /aria-valuenow="12.5"/)
assert.match(overview, /href="#\/keys"/)
const layout = await renderToString(h(EAdminLayout, {
  title: 'Demo', home: '/', active: '/', page: 'Home', menu: [],
}, { footer: () => h(EAccountMenu, {
  name: 'Demo User', currentRole: 'user', roles: [{ value: 'user', label: 'Member' }],
}) }))
assert.match(layout, /Demo User/)
assert.match(layout, /Member/)

assert.match(await renderToString(h(ai.EAIMessage, { role: 'assistant' }, () => 'AI 回复')), /AI 回复/)
console.log('fresh EUI tgz: root/subpaths + lifecycle + real EUI SSR passed')
