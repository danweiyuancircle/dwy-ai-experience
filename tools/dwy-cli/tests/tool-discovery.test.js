import { test } from 'node:test'
import assert from 'node:assert/strict'
import fs from 'fs-extra'
import os from 'node:os'
import path from 'node:path'
import { scanSkills } from '../src/sync.js'
import { syncAll } from '../src/sync-all.js'

test('公开和隐藏 Skill 共用唯一入口，专项约束随模板分发', async () => {
  const skills = await scanSkills(path.resolve('templates/ai-tools'))
  const names = new Set(skills.map(skill => skill.name))
  assert.equal(names.size, skills.length)
  for (const name of ['dwy-tech', 'dwy-dev', 'dwy-test', 'dwy-debug', 'dwy-security', 'dwy-performance', 'dwy-ops']) {
    const skill = skills.find(item => item.name === name)
    assert.equal(skill?.category, '通用', name)
    const content = await fs.readFile(path.join(skill.sourcePath, 'SKILL.md'), 'utf8')
    assert.ok(content.split('\n').includes('name: ' + name), name)
  }
})

test('设计模式随通用技能分发，开发、独立审查与项目审计均能引用', async () => {
  const skills = await scanSkills(path.resolve('templates/ai-tools'))
  const name = 'dwy-design-patterns'
  const skill = skills.find(item => item.name === name)
  assert.equal(skill?.category, '通用')
  const read = file => fs.readFile(path.join(skill.sourcePath, file), 'utf8')
  const guide = await read('SKILL.md')
  assert.match(guide, /^name: dwy-design-patterns$/m)
  assert.match(guide, /不安装/)
  assert.match(guide, /references\/scenarios\.md/)
  const examples = await read('references/scenarios.md')
  for (const scenario of ['微信', '支付宝', '聊天', '播控', '简单映射']) {
    assert.ok(examples.includes(scenario), scenario)
  }
  for (const file of ['dwy-dev/SKILL.md', 'dwy-dev/references/review-guide.md',
    'dwy-audit/SKILL.md', 'dwy-audit/references/architecture.md']) {
    assert.ok((await read('../' + file)).includes(name), file)
  }
})

test('通用架构 Skill 在开发前设计契约，开发后核对实现', async () => {
  const skills = await scanSkills(path.resolve('templates/ai-tools'))
  const architecture = skills.find(item => item.name === 'dwy-architecture')
  assert.equal(architecture?.category, '通用')
  const guide = await fs.readFile(path.join(architecture.sourcePath, 'SKILL.md'), 'utf8')
  assert.match(guide, /^name: dwy-architecture$/m)
  assert.match(guide, /契约不变的.*不触发/)
  assert.match(guide, /外部依赖/)
  assert.match(guide, /契约验收/)
  const workflow = await fs.readFile(path.join(architecture.sourcePath, '../dwy-dev/SKILL.md'), 'utf8')
  const [before, during, after] = workflow.split(/^## \d+\./m).slice(1)
  assert.match(before, /dwy-architecture/)
  assert.match(during, /契约.*确认/)
  assert.match(after, /契约验收/)
})

test('工具发现、架构和设计模式 Skill 可通过已有同步流程完整安装到各 CLI', async t => {
  const sourceDir = path.resolve('templates/ai-tools')
  const skills = await scanSkills(sourceDir)
  assert.ok(!skills.some(item => item.name === 'dwy-open-source-selection'))
  const skill = skills.find(item => item.name === 'dwy-tech')
  const patterns = skills.find(item => item.name === 'dwy-design-patterns')
  const architecture = skills.find(item => item.name === 'dwy-architecture')
  assert.ok(skill, '新增 Skill 必须能被 CLI 发现')
  assert.equal(skill.category, '通用')
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-tech-'))
  t.after(() => fs.remove(root))
  const homeDir = path.join(root, 'home'), projectDir = path.join(root, 'project')
  const codexHome = path.join(homeDir, '.codex')
  await fs.ensureDir(projectDir)
  await syncAll({ sourceDir, projectDir, homeDir, codexHome,
    selectedPlatforms: ['claude', 'codex', 'opencode'], selected: { skills: [skill, patterns, architecture] }, contentTypes: ['skills'] })
  const original = await fs.readFile(path.join(skill.sourcePath, 'SKILL.md'), 'utf8')
  assert.match(original, /references\/open-source-selection\.md/)
  for (const dir of ['.claude/skills', '.agents/skills', '.opencode/skills']) {
    for (const file of ['SKILL.md', 'references/scenarios.md']) {
      assert.equal(await fs.readFile(path.join(projectDir, dir, patterns.name, file), 'utf8'),
        await fs.readFile(path.join(patterns.sourcePath, file), 'utf8'))
    }
    assert.equal(await fs.readFile(path.join(projectDir, dir, skill.name, 'SKILL.md'), 'utf8'), original)
    assert.equal(await fs.readFile(path.join(projectDir, dir, architecture.name, 'SKILL.md'), 'utf8'),
      await fs.readFile(path.join(architecture.sourcePath, 'SKILL.md'), 'utf8'))
    const selection = await fs.readFile(path.join(projectDir, dir, skill.name, 'references/open-source-selection.md'), 'utf8')
    assert.match(selection, /3–5 个/)
    assert.match(selection, /7 天/)
    assert.match(selection, /商用/)
  }
})
