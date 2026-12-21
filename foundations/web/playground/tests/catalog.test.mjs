import assert from 'node:assert/strict'
import test from 'node:test'
import { readFileSync, readdirSync } from 'node:fs'
import { runnerImport } from 'vite'
import { fileURLToPath } from 'node:url'
const load = async path => (await runnerImport(fileURLToPath(new URL(path, import.meta.url)), { configFile: false })).module
const { modules, getActiveModuleKey } = await load('../src/data/nav-config.ts')

const source = path => readFileSync(new URL('../src/' + path, import.meta.url), 'utf8')
const paths = modules.flatMap(m => m.categories.flatMap(c => c.items.map(i => i.path)))

test('前端四个库和完整后台共享导航，保留独立服务端入口', () => {
  for (const path of ['/', '/eui', '/ekit', '/eauth', '/admin/dashboard']) {
    assert.equal(getActiveModuleKey(path), 'frontend')
    assert.ok(paths.includes(path), path)
  }
  assert.equal(getActiveModuleKey('/eadmin'), 'management')
  assert.equal(getActiveModuleKey('/eapi'), 'eapi')
})

test('前端导航与组件路由双向可达', () => {
  const routes = Array.from(source('router.ts').matchAll(/path: '(\/[^']*)'/g), match => match[1])
  const docs = path => getActiveModuleKey(path) === 'frontend' && path !== '/admin' && !path.startsWith('/admin/')
  for (const [, child] of source('router.ts').matchAll(/path: '([^/'][^']*)'/g)) {
    assert.ok(paths.includes('/admin/' + child), child)
  }
  for (const path of paths.filter(docs)) assert.ok(routes.includes(path), path)
  for (const path of routes.filter(docs)) assert.ok(paths.includes(path), path)
})

test('每个 EUI 组件目录都能找到演示，含动效和排版页内的组件', () => {
  const demo = { transition: 'motion', 'expandable-text': 'typography' }
  for (const entry of readdirSync(new URL('../../eui/src/components/', import.meta.url), { withFileTypes: true })) {
    if (!entry.isDirectory()) continue
    const path = '/eui/' + (demo[entry.name] ?? entry.name)
    assert.ok(paths.includes(path), path)
  }
})

test('全站搜索能找到每个 EKit API 与管理模板，后置关键词也可检索', async () => {
  const { search } = await load('../src/data/search-index.ts')
  const entry = source('../../eui/src/kit/index.ts')
  for (const [, names] of entry.matchAll(/export\s*\{([^}]+)\}/g)) {
    for (const name of names.split(',').map(s => s.trim()).filter(Boolean)) {
      assert.ok(search(name).some(result => result.path.startsWith('/ekit/')), name)
    }
  }
  for (const name of ['EPageTable', 'EChartCard', 'EAdminLogin', 'usePagedList', 'ETransition']) {
    assert.ok(search(name).length, name)
  }
})

test('每个管理组件都有独立文档、真实示例和集成路由', async () => {
  const { adminExamples } = await load('../src/data/admin-catalog.ts')
  const views = readdirSync(new URL('../src/views/admin/', import.meta.url))
  const router = source('router.ts')
  const exports = ['index.ts', 'components/index.ts'].flatMap(file =>
    [...source('../../eui/src/admin/' + file).matchAll(/export \{ ([^}]+)\}/g)]
      .flatMap(match => [...match[1].matchAll(/\bE[A-Z]\w*/g)].map(item => item[0])))
  assert.deepEqual(adminExamples.flatMap(example => Object.keys(example.components)).sort(), exports.sort())
  const { search } = await load('../src/data/search-index.ts')
  for (const example of adminExamples) {
    assert.ok(views.includes(example.view + '.vue'), example.view)
    assert.ok(router.includes("path: '" + example.preview.slice('/admin/'.length) + "'"), example.preview)
    for (const name of Object.keys(example.components)) {
      assert.ok(paths.includes('/eadmin/' + name), name)
      assert.equal(search(name)[0]?.path, '/eadmin/' + name)
    }
  }
})
