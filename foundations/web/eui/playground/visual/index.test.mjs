import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { test } from 'node:test'
import { visualExamples } from './index.ts'

test('图表和动效各公开组件只收录一次，独立懒加载真实示例', () => {
  const entries = ['charts', 'motion'].flatMap(entry => {
    const source = readFileSync(new URL(`../../src/${entry}/index.ts`, import.meta.url), 'utf8')
    return [...source.matchAll(/export \{ default as (\w+) \}/g)].map(match => match[1])
  })
  assert.deepEqual(visualExamples.flatMap(item => item.names.split(' ')).sort(), entries.sort())
  assert.equal(new Set(visualExamples.map(item => item.url)).size, visualExamples.length)
  for (const item of visualExamples) {
    assert.match(item.url, /^#\/play\/visual\/[\w-]+$/)
    assert.ok(item.title && item.description)
    const path = item.load.toString().match(/import\(['"](.+\.vue)['"]\)/)?.[1]
    assert.ok(path)
    const sample = readFileSync(new URL(path, import.meta.url), 'utf8')
    for (const name of item.names.split(' ')) assert.ok(sample.includes('<' + name + ' '), name)
  }
})
