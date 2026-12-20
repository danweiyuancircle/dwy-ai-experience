import test from 'node:test'
import assert from 'node:assert/strict'
import { sitePaths, guides, topics } from './pages.ts'

test('所有公开页可独立打开，教程的目标文档都有正文', () => {
  assert.deepEqual([...sitePaths].sort(), [
    '/', '/docs', '/docs/compute', '/docs/traffic-pack', '/forgot-password',
    '/login', '/pricing', '/register', '/tutorials',
  ])
  for (const topic of topics) {
    for (const [, target] of topic.links) {
      assert.ok(sitePaths.includes(target))
      assert.ok(guides[target].sections.length)
    }
  }
})
