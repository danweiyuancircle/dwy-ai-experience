import test from 'node:test'
import assert from 'node:assert/strict'
import path from 'node:path'
import os from 'node:os'
import fs from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import { interactiveSelect, scanRules, scanSkills } from '../src/sync.js'
import { syncAll } from '../src/sync-all.js'

const source = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../templates/ai-tools')
test('各平台的架构 Skill 可独立读取同一份四层规范', async () => {
  const standard = await fs.readFile(path.resolve(source, '../../../../docs/architecture-layers.md'), 'utf8')
  assert.match(standard, /App → Features → ProdBiz → SharedKit/)
  for (const platform of ['Android', 'Apple', 'Flutter', 'Go', 'HarmonyOS', 'Python', 'Vue']) {
    const name = platform === 'HarmonyOS' ? 'harmony' : platform.toLowerCase()
    const dir = path.join(source, 'skills', platform, `dwy-${name}-architecture`)
    const entry = await fs.readFile(path.join(dir, 'SKILL.md'), 'utf8')
    assert.ok(entry.includes('(references/architecture-layers.md)'), platform)
    assert.equal(await fs.readFile(path.join(dir, 'references/architecture-layers.md'), 'utf8'), standard, platform)
    assert.doesNotMatch(entry, /\bAssembly\b|biz[_-]?foundation/i, platform)
    const references = path.join(dir, 'references')
    for (const file of await fs.readdir(references)) {
      if (file.endsWith('.md')) {
        assert.doesNotMatch(await fs.readFile(path.join(references, file), 'utf8'), /\bAssembly\b|biz[_-]?foundation/i, file)
      }
    }
  }
})

test('审计结果与分项缓存留在项目 .dwy 下', async () => {
  const read = file => fs.readFile(path.join(source, 'skills', file), 'utf8')
  const pentest = await read('安全/dwy-pentest/SKILL.md')
  const config = await read('安全/dwy-pentest/scripts/lib/config.py')
  assert.ok(pentest.includes('{项目根目录}/.dwy/pentest-results/'))
  assert.ok(config.includes('DEFAULT_OUTPUT_DIR = Path(".dwy/pentest-results")'))
  const audit = await read('部署/dwy-deploy-audit/SKILL.md')
  const script = await read('部署/dwy-deploy-audit/scripts/run_all.sh')
  assert.ok(audit.includes('.dwy/deploy-audit/'))
  assert.ok(script.includes('.dwy/deploy-audit/'))
  assert.doesNotMatch(audit, /\/tmp\/dwy_audit_/)
})

const expected = ['dwy-python', 'dwy-python-architecture', 'dwy-fastapi', 'dwy-python-appkit', 'dwy-vue', 'dwy-vue-architecture', 'dwy-vue-stack', 'dwy-vue-appkit', 'dwy-apple-appkit', 'dwy-android', 'dwy-android-architecture', 'dwy-flutter', 'dwy-harmony', 'dwy-harmony-architecture', 'dwy-postgres', 'dwy-redis', 'dwy-alembic']

test('语言与基础库技能可发现，引用资料存在，Python 和 Vue 规则已迁移', async () => {
  const skills = await scanSkills(source)
  assert.equal(skills.some(skill => skill.name === 'dwy-python-api'), false)
  for (const name of ['dwy-harmony', 'dwy-harmony-architecture']) {
    assert.equal(skills.find(item => item.name === name)?.category, 'HarmonyOS')
  }
  for (const name of expected) {
    const skill = skills.find(item => item.name === name)
    assert.ok(skill, `缺少 ${name}`)
    const content = await fs.readFile(path.join(skill.sourcePath, 'SKILL.md'), 'utf8')
    for (const match of content.matchAll(/\]\((references\/[^)#]+\.md)\)/g)) {
      await fs.access(path.join(skill.sourcePath, match[1]))
    }
  }
  const rules = await scanRules(source)
  assert.equal(rules.filter(rule => /^dwy-(python|vue)-/.test(rule.name)).length, 0)
  assert.deepEqual(rules, [])
})

test('调试构建入口按操作和目标加载资料，保留独立的构建缓存流程', async () => {
  const skills = await scanSkills(source)
  assert.ok(!skills.some(item => ['dwy-build-cache', 'dwy-apple-debug'].includes(item.name)))
  const skill = skills.find(item => item.name === 'dwy-debug-build-run')
  assert.equal(skill?.category, '通用')
  const baseline = await fs.readFile(path.join(source, 'AGENTS.md'), 'utf8')
  assert.match(baseline, /仅盘点时不删除/)
  const content = await fs.readFile(path.join(skill.sourcePath, 'SKILL.md'), 'utf8')
  const description = content.match(/^description: (.+)$/m)?.[1]
  for (const rule of [baseline, description]) {
    assert.match(rule, /实际执行编译、构建、打包或会触发构建的测试/)
    assert.match(rule, /用户明确要求.*构建缓存/)
    assert.match(rule, /仅.*报错.*日志.*配置.*不触发/)
  }
  assert.match(baseline, /必须使用 `dwy-debug-build-run`/)
  assert.match(content, /只读.*目标/)
  assert.doesNotMatch(content, /xcodebuild|simctl|LaunchServices|App Store Connect|DerivedData/)
  const reference = name => fs.readFile(path.join(skill.sourcePath, 'references', name + '.md'), 'utf8')
  for (const name of ['build-cache', 'web', 'desktop', 'mobile', 'service', 'apple']) {
    assert.ok(content.includes(`references/${name}.md`), name)
    await reference(name)
  }
  assert.match(await reference('web'), /热更新/)
  const cache = await reference('build-cache')
  assert.match(cache, /Jenkins.*不检查本机缓存/)
  assert.match(cache, /包括历史遗留项，直接清理/)
  assert.match(cache, /无法排除并发写入时跳过/)
  assert.match(cache, /复测同一卷可用字节/)
})

test('剩余技术栈和流程规则均有技能替代，模板不再分发 Rules', async () => {
  assert.deepEqual(await scanRules(source), [])
})

test('没有可选规则时跳过 Rules 交互', async () => {
  const selected = await interactiveSelect({ rules: [] }, { rules: new Set() }, { types: ['rules'] })
  assert.deepEqual(selected.rules, [])
})

test('无状态旧规则在确认后清理，不依赖选择技能，保留手写内容', async t => {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-rule-migration-'))
  t.after(() => fs.rm(root, { recursive: true, force: true }))
  const projectDir = path.join(root, 'project'), homeDir = path.join(root, 'home')
  await fs.mkdir(projectDir, { recursive: true })
  await fs.mkdir(path.join(projectDir, '.claude/rules'), { recursive: true })
  const personalRule = path.join(projectDir, '.claude/rules/dwy-python-core.md')
  await fs.writeFile(personalRule, '# 个人内容')
  const agents = path.join(projectDir, 'AGENTS.md')
  await fs.writeFile(agents, '# 手写内容\n\n<!-- DWY-RULES:START 由 dwy 交互式同步生成，请勿手动编辑此区块 -->\n\n<!-- dwy-rule: dwy-python-core.md -->\n\n# 旧规则\n\n<!-- dwy-rule: custom.md -->\n\n# 未知规则\n\n<!-- DWY-RULES:END -->\n')
  const opts = { sourceDir: source, projectDir, homeDir, codexHome: path.join(homeDir, '.codex'),
    scope: 'project', selectedPlatforms: ['codex', 'claude'], contentTypes: ['skills', 'rules'], confirmed: true }
  await syncAll({ ...opts, confirmed: false, selected: { skills: [{ name: 'dwy-python' }], rules: [] } })
  assert.match(await fs.readFile(agents, 'utf8'), /旧规则/)
  assert.equal(await fs.readFile(personalRule, 'utf8'), '# 个人内容')
  await syncAll({ ...opts, selected: { skills: [], rules: [] } })
  const result = await fs.readFile(agents, 'utf8')
  assert.match(result, /手写内容/)
  assert.doesNotMatch(result, /旧规则/)
  assert.match(result, /未知规则/)
  assert.equal(await fs.readFile(personalRule, 'utf8'), '# 个人内容')
  await assert.rejects(fs.access(path.join(projectDir, '.agents/skills/dwy-python/SKILL.md')))
})

test('多条旧托管规则清理后保留项目手写内容和未知规则', async t => {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-multi-rule-migration-'))
  t.after(() => fs.rm(root, { recursive: true, force: true }))
  const projectDir = path.join(root, 'project'), homeDir = path.join(root, 'home')
  await fs.mkdir(projectDir, { recursive: true })
  const names = ['dwy-android-core.md', 'dwy-android-support-only.md', 'dwy-code-craft.md', 'dwy-git-commit.md', 'dwy-prod-branch.md']
  const sections = [...names, 'custom.md'].map(name => `<!-- dwy-rule: ${name} -->\n\n# ${name}`)
  const agents = path.join(projectDir, 'AGENTS.md')
  await fs.writeFile(agents, `# 项目手写内容\n\n<!-- DWY-RULES:START 由 dwy 交互式同步生成，请勿手动编辑此区块 -->\n\n${sections.join('\n\n')}\n\n<!-- DWY-RULES:END -->\n`)
  await syncAll({ sourceDir: source, projectDir, homeDir, codexHome: path.join(homeDir, '.codex'),
    scope: 'project', selectedPlatforms: ['codex'], contentTypes: ['skills', 'rules'], confirmed: true,
    selected: { skills: [], rules: [] } })
  const content = await fs.readFile(agents, 'utf8')
  assert.match(content, /项目手写内容/)
  assert.match(content, /custom\.md/)
  for (const name of names) assert.ok(!content.includes(`dwy-rule: ${name}`), name)
  await assert.rejects(fs.access(path.join(projectDir, '.agents/skills/dwy-android/SKILL.md')))
})

test('鸿蒙 Skill 移到普通分类后仍可迁移旧 Claude Rules', async t => {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-harmony-rule-migration-'))
  t.after(() => fs.rm(root, { recursive: true, force: true }))
  const projectDir = path.join(root, 'project'), homeDir = path.join(root, 'home')
  const ruleDir = path.join(projectDir, '.claude', 'rules')
  const stateDir = path.join(projectDir, '.dwy')
  await fs.mkdir(ruleDir, { recursive: true })
  await fs.mkdir(stateDir, { recursive: true })
  const skill = (await scanSkills(source)).find(item => item.name === 'dwy-harmony')
  assert.ok(skill)
  const managed = ['dwy-arkts-strict.md', 'dwy-arkts-ui-build.md', 'dwy-arkts-ui-design.md']
  const customized = 'dwy-harmony-pitfalls.md'
  for (const name of managed) {
    await fs.copyFile(path.join(skill.sourcePath, 'references', name), path.join(ruleDir, name))
  }
  await fs.access(path.join(skill.sourcePath, 'references', customized))
  const customContent = '# 项目补充的鸿蒙规则\n'
  await fs.writeFile(path.join(ruleDir, customized), customContent)
  await fs.writeFile(path.join(stateDir, 'sync-state.json'), JSON.stringify({ version: 1, platforms: {
    claude: { skills: [], rules: [...managed, customized], hooks: [], commands: [] },
  } }))
  await syncAll({ sourceDir: source, projectDir, homeDir, codexHome: path.join(homeDir, '.codex'),
    scope: 'project', selectedPlatforms: ['claude'], contentTypes: ['skills', 'rules'], confirmed: true,
    selected: { skills: [{ name: skill.name }], rules: [] } })
  assert.deepEqual(await fs.readdir(ruleDir), [customized])
  assert.equal(await fs.readFile(path.join(ruleDir, customized), 'utf8'), customContent)
  await fs.access(path.join(projectDir, '.claude/skills', skill.name, 'SKILL.md'))
})

test('Cursor 不支持 Skills，迁移时保留历史 Cursor 规则', async t => {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-cursor-migration-'))
  t.after(() => fs.rm(root, { recursive: true, force: true }))
  const projectDir = path.join(root, 'project'), homeDir = path.join(root, 'home')
  const rule = path.join(projectDir, '.cursor/rules/dwy-python-core.mdc')
  await fs.mkdir(path.dirname(rule), { recursive: true })
  await fs.writeFile(rule, '# 旧规则')
  await fs.mkdir(path.join(projectDir, '.dwy'), { recursive: true })
  await fs.writeFile(path.join(projectDir, '.dwy/sync-state.json'), JSON.stringify({ version: 1, platforms: {
    cursor: { skills: [], rules: ['dwy-python-core.md'], hooks: [], commands: [] },
  } }))
  await syncAll({ sourceDir: source, projectDir, homeDir, codexHome: path.join(homeDir, '.codex'),
    scope: 'project', selectedPlatforms: ['cursor'], contentTypes: ['rules'], confirmed: true, selected: { rules: [] } })
  assert.equal(await fs.readFile(rule, 'utf8'), '# 旧规则')
})

test('Vue 和 Python 引用拆分后可迁移已同步的 Claude Rules，保留项目自定义内容', async t => {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-vue-rule-migration-'))
  t.after(() => fs.rm(root, { recursive: true, force: true }))
  const projectDir = path.join(root, 'project'), homeDir = path.join(root, 'home')
  const ruleDir = path.join(projectDir, '.claude', 'rules')
  const stateDir = path.join(projectDir, '.dwy')
  await fs.mkdir(ruleDir, { recursive: true })
  await fs.mkdir(stateDir, { recursive: true })
  const skills = await scanSkills(source)
  const managed = [
    ['dwy-python-appkit', 'dwy-python-base-lib.md'],
    ['dwy-vue-stack', 'dwy-vue-testing.md'],
    ['dwy-vue-appkit', 'dwy-vue-base-lib.md'],
  ]
  for (const [skillName, ruleName] of managed) {
    const skill = skills.find(item => item.name === skillName)
    assert.ok(skill, `缺少 ${skillName}`)
    await fs.copyFile(path.join(skill.sourcePath, 'references', ruleName), path.join(ruleDir, ruleName))
  }
  const customRule = 'dwy-vue-core.md'
  const customContent = '# 项目自定义 Vue 规则\n'
  await fs.writeFile(path.join(ruleDir, customRule), customContent)
  await fs.writeFile(path.join(stateDir, 'sync-state.json'), JSON.stringify({ version: 1, platforms: {
    claude: { skills: [], rules: [...managed.map(([, name]) => name), customRule], hooks: [], commands: [] },
  } }))
  await syncAll({ sourceDir: source, projectDir, homeDir, codexHome: path.join(homeDir, '.codex'),
    scope: 'project', selectedPlatforms: ['claude'], contentTypes: ['skills', 'rules'], confirmed: true,
    selected: { skills: [{ name: 'dwy-vue' }], rules: [] } })
  assert.deepEqual(await fs.readdir(ruleDir), [customRule])
  assert.equal(await fs.readFile(path.join(ruleDir, customRule), 'utf8'), customContent)
  const installed = path.join(projectDir, '.claude/skills')
  await fs.access(path.join(installed, 'dwy-vue', 'SKILL.md'))
  await assert.rejects(fs.access(path.join(installed, 'dwy-vue-stack')))
  await assert.rejects(fs.access(path.join(installed, 'dwy-vue-appkit')))
})
