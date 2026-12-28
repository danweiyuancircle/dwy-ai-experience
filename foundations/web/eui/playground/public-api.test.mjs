import test from 'node:test'
import assert from 'node:assert/strict'
import { publicApi } from './public-api.mjs'
import { readFileSync } from 'node:fs'

test('按 package.json 覆盖全部入口，区分运行时导出、类型和主题', () => {
  const pkg = JSON.parse(readFileSync(new URL('../package.json', import.meta.url)))
  const api = publicApi()
  assert.deepEqual(api.map(m => m.path), Object.keys(pkg.exports).map(key => pkg.name + key.slice(1)))
  for (const m of api) {
    assert.ok(m.items.length, m.path)
    assert.equal(new Set(m.items.map(i => i.name)).size, m.items.length)
  }
  const kind = (path, name) => api.find(m => m.path === pkg.name + path).items.find(item => item.name === name)?.kind
  assert.equal(kind('', 'EButton'), '组件')
  assert.equal(kind('/kit', 'HttpClient'), '类型')
  assert.equal(kind('/kit', 'maskPhone'), '函数')
  assert.equal(kind('/auth/account', 'EAccountSettings'), '组件')
  assert.equal(kind('/admin/components', 'EPageTable'), '组件')
  assert.equal(kind('/theme', 'theme.css'), '样式')
})
