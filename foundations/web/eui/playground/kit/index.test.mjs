import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { test } from 'node:test'
import { kitExamples } from './index.ts'

test('十类工具各有独立入口，按模块覆盖 kit 的运行时导出', () => {
  const source = readFileSync(new URL('../../src/kit/index.ts', import.meta.url), 'utf8')
  const modules = new Map()
  for (const [, names, group] of source.matchAll(/export\s*\{([^}]+)\}\s*from\s*['"]\.\/([\w-]+)/g)) {
    modules.set(group, [...(modules.get(group) ?? []), ...names.split(',').map(s => s.trim()).filter(Boolean)])
  }
  assert.equal(kitExamples.length, 10)
  for (const entry of kitExamples) {
    assert.ok(entry.title && entry.description)
    assert.equal(typeof entry.load, 'function')
    const key = entry.url.replace(/^#\/play\/kit\//, '')
    assert.equal(entry.url, '#/play/kit/' + key)
    assert.deepEqual(entry.names.split(' ').sort(), modules.get(key)?.sort())
    modules.delete(key)
  }
  assert.equal(modules.size, 0)
})
