import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { spawnSync } from 'node:child_process'

test('默认主题独立于旧样式，覆盖浅色、深色和可换色预设', () => {
  const css = readFileSync(new URL('../src/theme/defaults.css', import.meta.url), 'utf8')
  const entry = readFileSync(new URL('../src/theme/theme.css', import.meta.url), 'utf8')
  assert.doesNotMatch(entry, /tokens\.css|dark\.css|presets\.css/)
  assert.match(css, /:root,\s*\.theme-blue\s*\{[^}]*--primary: oklch\(0.488 0.243 264.376\)/)
  assert.match(css, /\.dark,\s*\.theme-blue.dark\s*\{[^}]*--primary: oklch\(0.424 0.199 265.638\)/)
  assert.match(css, /\.theme-neutral\s*\{[^}]*--sidebar:/)
  assert.match(css, /\.theme-green.dark\s*\{/)
  assert.doesNotMatch(css, /--(?:success|info|warning|error):/)
})

test('同步器拒绝执行主题表达式', () => {
  const mock = 'globalThis.fetch = async () => new Response("export const THEMES = [process.exit(12)]")'
  const result = spawnSync(process.execPath, ['--import', 'data:text/javascript,' + encodeURIComponent(mock), 'scripts/sync-ui.mjs', 'theme'], {
    cwd: new URL('../', import.meta.url), encoding: 'utf8',
  })
  assert.equal(result.status, 1)
  assert.match(result.stderr, /主题格式/)
})
