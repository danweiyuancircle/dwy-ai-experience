import assert from 'node:assert/strict'
import test from 'node:test'
import { fileURLToPath } from 'node:url'
import { runnerImport } from 'vite'

const { module: { active, workspace, record, validateMembers } } = await runnerImport(
  fileURLToPath(new URL('../src/views/admin/members.ts', import.meta.url)), { configFile: false },
)

test('乱序列、无效行、重复邮箱与覆盖预览都不修改原值', () => {
  const existing = [{ email: 'a@example.com', name: '甲', department: '研发', status: '已停用' }]
  const rows = [['A@example.com', '乙', '产品'], ['invalid', '丙', '运营'], ['b@example.com', '丁', '财务'], ['b@example.com', '戊', '设计']]
  const skip = validateMembers(existing, rows, 3, [1, 0, 2], false)
  assert.equal(skip.count, 1)
  assert.equal(skip.errors.length, 3)
  assert.equal(skip.members[1].name, '丁')
  const replace = validateMembers(existing, rows, 3, [1, 0, 2], true)
  assert.equal(replace.count, 2)
  assert.equal(replace.errors.length, 1)
  assert.equal(replace.members[0].status, '已停用')
  assert.equal(replace.members[1].name, '戊')
  assert.equal(existing[0].name, '甲')
})

test('工作空间隔离成员与操作记录', () => {
  record('测试')
  workspace.value = 'studio'
  assert.equal(active.value.log.length, 0)
  assert.equal(active.value.members.length, 0)
  workspace.value = 'star'
  assert.equal(active.value.log[0].action, '测试')
})
