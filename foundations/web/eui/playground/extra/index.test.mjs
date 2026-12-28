import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import test from 'node:test'
import { extraExamples } from './index.ts'

test('每个补充组件恰有一处可打开的交互示例', () => {
  const names = 'EStatistic EStepper ETypography EAccountSummary EActionLinkCard EActivityLog EAdvancedFilter EBatchActionBar EColumnSettings EImportWizard EMetricSection EOverviewCard ESettingsRow EWorkspaceSwitcher'
  assert.deepEqual(extraExamples.flatMap(item => item.names.split(' ')).sort(), names.split(' ').sort())
  assert.equal(new Set(extraExamples.map(item => item.url)).size, extraExamples.length)
  for (const item of extraExamples) {
    assert.match(item.url, /^#\/play\/extra\/[a-z-]+$/)
    const [, path] = item.load.toString().match(/import\(['"](.+\.vue)['"]\)/)
    const source = readFileSync(new URL(path, import.meta.url), 'utf8')
    for (const name of item.names.split(' ')) assert.ok(source.includes('<' + name), name)
    assert.match(source, /@click|v-model/)
  }
})
