import { test } from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs/promises'
import path from 'node:path'
import { scanSkills } from '../src/sync.js'

test('仅按用户明确要求管理项目本地关键笔记', async () => {
  const source = path.resolve('templates/ai-tools')
  const skill = (await scanSkills(source)).find(item => item.name === 'dwy-project-key-note')
  assert.ok(skill)
  const content = await fs.readFile(path.join(skill.sourcePath, 'SKILL.md'), 'utf8')
  const baseline = await fs.readFile(path.join(source, 'AGENTS.md'), 'utf8')
  for (const rule of [baseline, content]) {
    assert.match(rule, /仅在用户明确要求.*新增、查询、修改或删除/)
    assert.ok(rule.includes('.dwy/key-note.md'))
    assert.doesNotMatch(rule, /至少两次|主动记录|主动维护本地笔记|沉淀经验/)
  }
  assert.match(content, /只查询时不创建文件、不改忽略规则/)
  assert.match(content, /git ls-files/)
  assert.match(content, /git rev-parse --git-path info\/exclude/)
  assert.match(content, /git check-ignore/)
  assert.match(content, /密钥原文/)
  assert.match(content, /0600/)
  assert.match(content, /不自动迁移/)
})
