import { test } from 'node:test'
import assert from 'node:assert/strict'
import { consoleMenu } from './menu.ts'

test('控制台菜单按 Cloud 的顺序保留独立入口和图标', () => {
  assert.deepEqual(consoleMenu.map(item => item.title), ['我的概览', '因子', '用量统计', '账单详情', 'API Key', '个人设置'])
  assert.deepEqual(consoleMenu.flatMap(item => item.children ?? [item]).map(item => item.url), [
    '/dashboard', '/factors/all', '/factors', '/factor-subscriptions', '/factor-board',
    '/quota', '/orders', '/usage', '/keys', '/settings',
  ])
  assert.ok(consoleMenu.every(item => item.title && item.icon))
})
