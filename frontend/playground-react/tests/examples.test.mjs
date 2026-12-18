import test from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync, readdirSync } from 'node:fs'

test('每个公开组件有独立菜单和可复制的示例', async () => {
  const catalog = readFileSync(new URL('../src/catalog.ts', import.meta.url), 'utf8')
  const entries = [...catalog.matchAll(/^  \['([\w-]+)', '[^']+', '[^']+', '[^']+', '(E\w+)'\]/gm)]
  for (const entry of ['', '/auth', '/payment', '/motion', '/charts', '/admin']) {
    const api = await import('@dwydev/eui-react' + entry)
    for (const name of Object.keys(api).filter(name => /^E[A-Z]/.test(name))) {
      const pages = entries.filter(([, , component]) => component === name)
      assert.equal(pages.length, 1, name)
      const source = readFileSync(new URL('../src/examples/' + pages[0][1] + '.tsx', import.meta.url), 'utf8')
      assert.match(source, new RegExp('<' + name + '\\b'))
    }
  }
})

test('每个导航项对应一份可复制的独立示例，且没有孤立示例', () => {
  const path = new URL('../src/examples/', import.meta.url)
  const catalog = readFileSync(new URL('../src/catalog.ts', import.meta.url), 'utf8')
  const pages = [...catalog.matchAll(/^  \['([\w-]+)',/gm)].map(([, id]) => id + '.tsx')
  assert.ok(pages.length)
  assert.deepEqual(pages.sort(), readdirSync(path).filter(name => name.endsWith('.tsx')).sort())
  for (const page of pages) {
    const code = readFileSync(new URL(page, path), 'utf8')
    assert.match(code, /export default function E/)
    assert.match(code, /from '@dwydev\/eui-react/)
    assert.doesNotMatch(code, /from ['"]\.|@dwydev\/eui['"]/)
    if (code.includes('@dwydev/eui-react/admin')) {
      assert.ok(catalog.includes("['" + page.slice(0, -4) + "', '业务组件 · 后台'"))
    }
  }
})

test('画廊示例可直接用作新站入口，安装包与当前版本一致', () => {
  const { version } = JSON.parse(readFileSync(new URL('../../eui-react/package.json', import.meta.url), 'utf8'))
  const code = readFileSync(new URL('../src/examples/studio.tsx', import.meta.url), 'utf8')
  const main = readFileSync(new URL('../src/main.tsx', import.meta.url), 'utf8')
  for (const file of [code, main]) assert.ok(file.includes('dwydev-eui-react-' + version + '.tgz'))
  assert.match(code, /import '@dwydev\/eui-react\/theme'/)
  assert.match(code, /<EConfigProvider>.*<EStudio \/>.*<\/EConfigProvider>/)
})

test('组件目录区分官方基础封装、EUI 组合和业务组件', () => {
  const catalog = readFileSync(new URL('../src/catalog.ts', import.meta.url), 'utf8')
  for (const [id, group] of [['button','shadcn/ui 基础封装'],['date','EUI 组合与扩展'],['payment-cashier','业务组件 · 支付'],['admin-shell','业务组件 · 后台']]) {
    assert.ok(catalog.includes("['" + id + "', '" + group + "'"), id)
  }
})
