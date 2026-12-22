import test from 'node:test'
import assert from 'node:assert/strict'
import fs from 'fs-extra'
import os from 'node:os'
import path from 'node:path'
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { syncAll, migrateSkills, refreshAll, buildPlatformDefaultsFromLocalState } from '../src/sync-all.js'
import { refreshSharedSkills } from '../src/skill-store.js'
import { buildSyncPlan, contentOptions, projectSkillChoices } from '../src/sync-plan.js'
import { buildCodexHooksJson } from '../src/sync-codex.js'

test('旧规则匹配任一历史模板才清理，保留手写修改', async t => {
  const opts = await fixture(t)
  const name = 'legacy.md'
  const dest = path.join(opts.projectDir, '.claude/rules', name)
  const previousDigests = ['第一版', '第二版'].map(text => createHash('sha256').update(text).digest('hex'))
  for (const text of ['第一版', '第二版', '第二版加项目说明']) {
    await fs.outputFile(dest, text)
    const plan = await buildSyncPlan({
      ...opts, scope: 'project', platforms: ['claude'], contentTypes: ['rules'],
      selected: { skills: [], rules: [] }, scans: { skills: [], rules: [{ name }], hooks: [] },
      projectState: { platforms: { claude: { rules: [name] } } }, globalState: { platforms: {} },
      migratedRuleSources: { [name]: { reference: path.join(opts.sourceDir, name), previousDigests } },
    })
    assert.equal(plan.operations.some(op => op.kind === 'legacy-rule'), text !== '第二版加项目说明')
  }
})

for (const scope of ['project', 'global']) {
  test(`${scope} 产品0到1 Skills 计划不包含外部安装，执行不调用 Git 或补装依赖`, async t => {
    const opts = await fixture(t)
    const dwyHome = path.join(opts.homeDir, '.dwy'), targetDir = path.join(dwyHome, 'skills')
    const binDir = path.join(opts.homeDir, 'bin'), calls = path.join(opts.homeDir, 'git-calls')
    await fs.move(path.join(opts.sourceDir, 'skills/通用/sample'), path.join(opts.sourceDir, 'skills/产品0到1/sample'))
    await fs.outputFile(path.join(binDir, 'git'), `#!${process.execPath}\nrequire('node:fs').appendFileSync(${JSON.stringify(calls)}, 'git called\\n'); process.exit(1)\n`, { mode: 0o755 })
    const previous = { PATH: process.env.PATH, DWY_HOME: process.env.DWY_HOME }
    process.env.PATH = `${binDir}${path.delimiter}${previous.PATH}`
    process.env.DWY_HOME = dwyHome
    t.after(() => {
      for (const [key, value] of Object.entries(previous)) {
        if (value === undefined) delete process.env[key]
        else process.env[key] = value
      }
    })
    const skill = { name: 'sample', category: '产品0到1', sourcePath: path.join(opts.sourceDir, 'skills/产品0到1/sample') }
    const plan = await buildSyncPlan({ ...opts, scope, platforms: ['codex'], contentTypes: ['skills'],
      selected: { skills: [skill], rules: [] }, scans: { skills: [skill], rules: [], hooks: [] },
      projectState: { platforms: {} }, globalState: { platforms: {} } })
    await t.test('只读计划没有外部安装操作', () => {
      assert.equal(plan.operations.some(operation => operation.kind === 'external-skills'), false)
    })
    await t.test('实际同步只安装所选共享 Skill', async () => {
      const operations = await syncAll({ ...opts, scope, selectedPlatforms: ['codex'], contentTypes: ['skills'] })
      assert.equal(await fs.pathExists(calls), false, '同步不得调用 Git 或下载外部依赖')
      assert.equal(operations.some(operation => operation.kind === 'external-skills'), false)
      assert.deepEqual(await fs.readdir(targetDir), ['sample'])
      const entry = path.join(scope === 'global' ? opts.homeDir : opts.projectDir, '.agents/skills/sample/SKILL.md')
      assert.equal(await fs.readFile(entry, 'utf8'), '# v1')
    })
  })
}

async function fixture(t) {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-explicit-sync-'))
  t.after(() => fs.remove(root))
  const sourceDir = path.join(root, 'templates'), projectDir = path.join(root, 'project'), homeDir = path.join(root, 'home')
  await fs.ensureDir(projectDir)
  await fs.outputFile(path.join(sourceDir, 'AGENTS.md'), '# global baseline')
  await fs.outputFile(path.join(sourceDir, 'skills/通用/sample/SKILL.md'), '# v1')
  await fs.outputFile(path.join(sourceDir, 'rules/通用/sample.md'), '# project rule')
  await fs.outputFile(path.join(sourceDir, 'hooks/通用/check.sh'), '#!/bin/sh\necho hook')
  await fs.outputJson(path.join(sourceDir, 'hook-manifests/hooks.json'), [{ name: 'check.sh', event: 'PreToolUse', platforms: ['claude', 'codex'] }])
  return { sourceDir, projectDir, homeDir, codexHome: path.join(homeDir, '.codex'), selectedPlatforms: ['claude', 'codex'],
    selected: { skills: [{ name: 'sample' }], rules: [{ name: 'sample.md' }], hooks: [] } }
}

test('再次同步只按 Enter 即保留本范围曾同步的平台，全局与项目互不串选', async t => {
  const opts = await fixture(t)
  const sync = (scope, ...selectedPlatforms) => syncAll({ ...opts, scope, selectedPlatforms, contentTypes: ['skills'] })
  await sync('global', 'opencode')
  await sync('global', 'claude')
  await sync('project', 'antigravity')

  for (const [scope, expected] of [['global', 'Codex、Claude Code、OpenCode'], ['project', 'Codex、Antigravity']]) {
    // 子进程隔离终端输入，只给平台多选页发送一次回车。
    const args = { ...opts, scope, selectedPlatforms: undefined, contentTypes: ['skills'] }
    const output = execFileSync(process.execPath, ['--input-type=module', '-e',
      "import { syncAll } from './src/sync-all.js'; await syncAll(JSON.parse(process.argv[1]))",
      JSON.stringify(args)], { cwd: path.resolve(import.meta.dirname, '..'), input: '\r', encoding: 'utf8', timeout: 10000 })
    assert.ok(output.includes(`平台：${expected}\n`), output)
  }
})

test('Antigravity 仅同步 Skills，和 Codex 共用项目入口，独立继承全局配置', async t => {
  const opts = await fixture(t)
  const local = path.join(opts.projectDir, '.agents/skills/sample')
  const shared = path.join(opts.homeDir, '.gemini/config/skills/sample')
  const sync = (scope, ...selectedPlatforms) => syncAll({ ...opts, scope, selectedPlatforms, contentTypes: ['skills'] })
  assert.deepEqual(contentOptions('project', ['antigravity']).map(item => item.value).sort(), ['baseline', 'hooks', 'skills'])
  const ops = await sync('project', 'codex', 'antigravity')
  assert.equal(ops.filter(op => op.kind === 'link-skill').length, 1)
  assert.ok((await buildPlatformDefaultsFromLocalState(opts.projectDir)).includes('antigravity'))
  await sync('global', 'codex')
  await migrateSkills(opts)
  assert.equal(await fs.readFile(path.join(local, 'SKILL.md'), 'utf8'), '# v1')
  await refreshAll(opts)
  assert.ok(await fs.pathExists(local))
  await sync('global', 'antigravity')
  assert.equal(await fs.pathExists(local), false)
  await fs.unlink(shared)
  await refreshAll(opts)
  assert.equal(await fs.readFile(path.join(shared, 'SKILL.md'), 'utf8'), '# v1')
})

test('单选 Antigravity 不写其他配置，刷新不会把项目入口登记给 Codex', async t => {
  const opts = await fixture(t)
  await syncAll({ ...opts, scope: 'project', selectedPlatforms: ['antigravity'], contentTypes: ['skills'] })
  await refreshAll(opts)
  const state = await fs.readJson(path.join(opts.projectDir, '.dwy/sync-state.json'))
  assert.deepEqual(Object.keys(state.platforms), ['antigravity'])
  assert.equal(await fs.pathExists(path.join(opts.projectDir, 'AGENTS.md')), false)
  assert.equal(await fs.readFile(path.join(opts.projectDir, '.agents/skills/sample/SKILL.md'), 'utf8'), '# v1')
})

test('refresh 将已启用的旧提交检查合并为一个，保留个人脚本', async t => {
  const opts = await fixture(t)
  const old = ['backtick', 'ai-signature', 'testcode', 'changelog'].map(name => 'pre-git-commit-' + name + '-check.sh')
  const manifest = path.join(opts.sourceDir, 'hook-manifests/hooks.json')
  const scripts = path.join(opts.sourceDir, 'hooks/通用')
  await fs.remove(scripts)
  for (const name of old) await fs.outputFile(path.join(scripts, name), '#!/bin/bash\nexit 0')
  await fs.outputJson(manifest, old.map(name => ({ name, event: 'PreToolUse', matcher: 'Bash' })))
  const selectedPlatforms = ['claude', 'codex', 'antigravity']
  await syncAll({ ...opts, selectedPlatforms, scope: 'project', contentTypes: ['hooks'] })
  const roots = ['.claude', '.codex', '.agents'].map(name => path.join(opts.projectDir, name))
  for (const root of roots) await fs.outputFile(path.join(root, 'hooks/personal.sh'), '# personal')
  await fs.remove(scripts)
  const name = 'pre-git-commit-check.sh'
  await fs.outputFile(path.join(scripts, name), '#!/bin/bash\nexit 0')
  await fs.outputJson(manifest, [{ name, event: 'PreToolUse', matcher: 'Bash' }])
  await refreshAll(opts)
  for (const root of roots) {
    assert.deepEqual((await fs.readdir(path.join(root, 'hooks'))).sort(), ['personal.sh', name])
    const config = await fs.readFile(path.join(root, root.endsWith('.claude') ? 'settings.json' : 'hooks.json'), 'utf8')
    assert.ok(config.includes(name))
    for (const previous of old) assert.ok(!config.includes(previous))
  }
})

test('Antigravity 项目和全局通用规范、真实提交检查、刷新与移除', async t => {
  const opts = await fixture(t)
  const sourceDir = path.resolve(import.meta.dirname, '../templates/ai-tools')
  const sync = (scope, contentActions) => syncAll({ ...opts, sourceDir, selected: {}, scope, contentActions,
    selectedPlatforms: ['antigravity'], contentTypes: ['hooks', 'baseline'] })
  const local = path.join(opts.projectDir, '.agents/hooks.json')
  const config = path.join(opts.homeDir, '.gemini/config/hooks.json')
  const baseline = path.join(opts.homeDir, '.gemini/AGENTS.md')
  const custom = { personal: { Stop: [{ type: 'command', command: 'echo done' }] } }
  await fs.outputJson(config, custom)
  await fs.outputFile(baseline, 'personal\n')
  await sync('project')
  assert.equal(Object.keys(await fs.readJson(local)).length, 2)
  assert.match(await fs.readFile(path.join(opts.projectDir, 'AGENTS.md'), 'utf8'), /DWY-BASELINE/)
  await sync('global')
  assert.equal(await fs.pathExists(local), false)
  assert.match(await fs.readFile(baseline, 'utf8'), /DWY-BASELINE/)
  await refreshAll({ ...opts, sourceDir })
  await sync('project')
  assert.equal(await fs.pathExists(local), false)
  const groups = await fs.readJson(config)
  assert.equal(Object.keys(groups).length, 3)
  const git = (...args) => execFileSync('git', args, { cwd: opts.projectDir })
  git('init', '-q')
  const fixtureValue = 'example-only'
  await fs.outputFile(path.join(opts.projectDir, 'example.js'), `// TESTCODE: fixture\nconst password = ${JSON.stringify(fixtureValue)}\n`)
  git('add', 'example.js')
  await fs.outputFile(path.join(opts.projectDir, 'CHANGELOG.md'), '## 未发布\n')
  git('add', 'CHANGELOG.md')
  for (const [key, group] of Object.entries(groups)) {
    if (key === 'personal') continue
    const [{ matcher, hooks }] = group.PreToolUse
    assert.equal(matcher, 'run_command')
    const run = CommandLine => JSON.parse(execFileSync('sh', ['-c', hooks[0].command], {
      cwd: opts.projectDir, input: JSON.stringify({ cwd: opts.projectDir, toolCall: { name: 'run_command', args: { CommandLine } } }),
    }))
    assert.equal(run('git status').decision, 'allow')
    if (key === 'dwy-pre-git-commit-check.sh') {
      assert.match(run('git commit -m "fix `word`"').reason, /命令替换/)
      assert.match(run('git commit -m "Co-Authored-By: Claude <noreply@anthropic.com>"').reason, /署名/)
      assert.equal(run('git commit -m check').decision, 'deny')
    }
    if (key.includes('sensitive')) {
      const result = run('git commit -m check')
      assert.equal(result.decision, 'force_ask')
      assert.doesNotMatch(result.reason, /example-only/)
    }
  }
  await sync('global', { hooks: 'remove', baseline: 'remove' })
  assert.deepEqual(await fs.readJson(config), custom)
  assert.equal((await fs.readFile(baseline, 'utf8')).trim(), 'personal')
})

test('项目仅选 Skills：全局规范、项目 Rules、Hooks 及其状态全部保留', async t => {
  const opts = await fixture(t)
  await fs.outputFile(path.join(opts.projectDir, 'AGENTS.md'), '# keep project')
  await fs.outputFile(path.join(opts.homeDir, '.claude/CLAUDE.md'), '# keep global')
  await fs.outputFile(path.join(opts.projectDir, '.claude/hooks/local.sh'), '# keep hook')
  await fs.outputJson(path.join(opts.projectDir, '.dwy/sync-state.json'), { version: 1, platforms: {
    claude: { skills: [], rules: ['old.md'], hooks: ['local.sh'], commands: [] },
  } })
  await syncAll({ ...opts, contentTypes: ['skills'] })
  assert.equal(await fs.readFile(path.join(opts.projectDir, 'AGENTS.md'), 'utf8'), '# keep project')
  assert.equal(await fs.readFile(path.join(opts.homeDir, '.claude/CLAUDE.md'), 'utf8'), '# keep global')
  assert.equal(await fs.readFile(path.join(opts.projectDir, '.claude/hooks/local.sh'), 'utf8'), '# keep hook')
  assert.equal(await fs.pathExists(path.join(opts.projectDir, '.claude/settings.json')), false)
  const state = await fs.readJson(path.join(opts.projectDir, '.dwy/sync-state.json'))
  assert.deepEqual(state.platforms.claude.rules, ['old.md'])
  assert.deepEqual(state.platforms.claude.hooks, ['local.sh'])
})

test('全局仅选 Skills：不创建或修改项目 Rules 和全局规范', async t => {
  const opts = await fixture(t)
  await fs.outputFile(path.join(opts.projectDir, 'AGENTS.md'), '# project unchanged')
  await fs.outputFile(path.join(opts.homeDir, '.claude/CLAUDE.md'), '# global unchanged')
  await syncAll({ ...opts, scope: 'global', contentTypes: ['skills'] })
  assert.equal(await fs.readFile(path.join(opts.projectDir, 'AGENTS.md'), 'utf8'), '# project unchanged')
  assert.equal(await fs.readFile(path.join(opts.homeDir, '.claude/CLAUDE.md'), 'utf8'), '# global unchanged')
  assert.equal(await fs.pathExists(path.join(opts.homeDir, '.claude/settings.json')), false)
  assert.equal(await fs.pathExists(path.join(opts.projectDir, '.dwy/sync-state.json')), false)
})

test('项目同步按平台跳过全局入口，不改写全局原副本，只清理本地重复入口', async t => {
  const opts = await fixture(t)
  const global = path.join(opts.homeDir, '.claude/skills/sample')
  await fs.outputFile(path.join(global, 'SKILL.md'), '# keep global original')
  await fs.outputFile(path.join(opts.projectDir, '.claude/skills/sample/local.txt'), 'keep local')
  await syncAll({ ...opts, contentTypes: ['skills'] })
  assert.equal(await fs.readFile(path.join(global, 'SKILL.md'), 'utf8'), '# keep global original')
  assert.equal((await fs.lstat(global)).isDirectory(), true)
  assert.equal(await fs.pathExists(path.join(opts.projectDir, '.claude/skills/sample')), false)
  assert.equal((await fs.lstat(path.join(opts.projectDir, '.agents/skills/sample'))).isSymbolicLink(), true)
  const backupRoot = path.join(opts.projectDir, '.dwy/skill-backups')
  const backups = await fs.readdir(backupRoot)
  assert.equal(await fs.readFile(path.join(backupRoot, backups[0], 'local.txt'), 'utf8'), 'keep local')
})

test('sync 和 migrate 不刷新已有共享内容，refresh 才更新', async t => {
  const opts = await fixture(t)
  await syncAll({ ...opts, contentTypes: ['skills'] })
  await fs.outputFile(path.join(opts.sourceDir, 'skills/通用/sample/SKILL.md'), '# v2')
  await syncAll({ ...opts, contentTypes: ['skills'] })
  assert.equal(await fs.readFile(path.join(opts.homeDir, '.dwy/skills/sample/SKILL.md'), 'utf8'), '# v1')
  await migrateSkills(opts)
  assert.equal(await fs.readFile(path.join(opts.homeDir, '.dwy/skills/sample/SKILL.md'), 'utf8'), '# v1')
  await refreshSharedSkills(opts)
  assert.equal(await fs.readFile(path.join(opts.homeDir, '.dwy/skills/sample/SKILL.md'), 'utf8'), '# v2')
})

test('只有显式选择全局规范才更新用户入口，不能借全局流程写项目 Rules', async t => {
  const opts = await fixture(t)
  await fs.outputFile(path.join(opts.projectDir, 'AGENTS.md'), '# keep project')
  await syncAll({ ...opts, scope: 'global', contentTypes: ['baseline'] })
  assert.match(await fs.readFile(path.join(opts.homeDir, '.claude/CLAUDE.md'), 'utf8'), /global baseline/)
  assert.match(await fs.readFile(path.join(opts.codexHome, 'AGENTS.md'), 'utf8'), /global baseline/)
  assert.equal(await fs.readFile(path.join(opts.projectDir, 'AGENTS.md'), 'utf8'), '# keep project')
  assert.equal(await fs.pathExists(path.join(opts.homeDir, '.dwy/skills')), false)
  await assert.rejects(syncAll({ ...opts, scope: 'global', contentTypes: ['rules'] }), /不支持/)
  await syncAll({ ...opts, scope: 'project', contentTypes: ['baseline'] })
  assert.equal(await fs.readFile(path.join(opts.projectDir, 'AGENTS.md'), 'utf8'), '# keep project')
})

test('不支持的全局平台在确认前拒绝，取消不写任何文件', async t => {
  const opts = await fixture(t)
  await assert.rejects(syncAll({ ...opts, scope: 'global', selectedPlatforms: ['cursor'], contentTypes: ['rules'] }), /不支持/)
  await syncAll({ ...opts, contentTypes: ['skills'], confirmed: false })
  assert.deepEqual(await fs.readdir(opts.projectDir), [])
  assert.equal(await fs.pathExists(opts.homeDir), false)
})

test('内容选项按范围和平台过滤，项目 Skills 覆盖状态由真实全局入口决定', async t => {
  const opts = await fixture(t)
  assert.deepEqual(contentOptions('project', ['cursor']).map(item => item.value), ['rules'])
  assert.deepEqual(contentOptions('global', ['opencode']).map(item => item.value), ['skills', 'baseline'])
  const skills = [{ name: 'sample', category: '通用' }]
  await fs.outputFile(path.join(opts.homeDir, '.claude/skills/sample/SKILL.md'), '# global')
  const [partial] = await projectSkillChoices(skills, opts.selectedPlatforms, opts)
  assert.equal(partial.disabled, false)
  assert.equal(partial.inherited, true)
  assert.match(partial.label, /Codex 可安装到项目/)
  await fs.outputFile(path.join(opts.homeDir, '.agents/skills/sample/SKILL.md'), '# global')
  const [covered] = await projectSkillChoices(skills, opts.selectedPlatforms, opts)
  assert.equal(covered.disabled, true)
  assert.equal(covered.inherited, true)
  assert.match(covered.label, /全局已启用/)
})

test('只选择项目 Rules 不清空 Skills 或 Hooks，返回清单不包含未选择类型', async t => {
  const opts = await fixture(t)
  await fs.outputFile(path.join(opts.projectDir, '.agents/skills/sample/SKILL.md'), '# keep old')
  await fs.outputJson(path.join(opts.projectDir, '.dwy/sync-state.json'), { version: 1, platforms: {
    codex: { skills: ['sample'], hooks: ['old.sh'], rules: [], commands: [] },
  } })
  const operations = await syncAll({ ...opts, contentTypes: ['rules'] })
  assert.equal(await fs.readFile(path.join(opts.projectDir, '.agents/skills/sample/SKILL.md'), 'utf8'), '# keep old')
  assert.equal(await fs.pathExists(path.join(opts.homeDir, '.dwy/skills')), false)
  assert.deepEqual(operations.map(item => item.kind), ['rules', 'state'])
  const state = await fs.readJson(path.join(opts.projectDir, '.dwy/sync-state.json'))
  assert.deepEqual(state.platforms.codex.skills, ['sample'])
  assert.deepEqual(state.platforms.codex.hooks, ['old.sh'])
})

test('只选择 Hooks 按支持平台自动同步，预览路径与实际脚本和配置对应', async t => {
  const opts = await fixture(t)
  const operations = await syncAll({ ...opts, selectedPlatforms: ['claude', 'codex', 'opencode'], contentTypes: ['hooks'] })
  assert.deepEqual(operations.map(item => item.kind), ['hooks', 'hooks', 'state'])
  for (const operation of operations) for (const dest of operation.paths) assert.equal(await fs.pathExists(dest), true, dest)
  assert.equal(await fs.pathExists(path.join(opts.projectDir, 'AGENTS.md')), false)
  assert.equal(await fs.pathExists(path.join(opts.homeDir, '.dwy/skills')), false)
  assert.equal(await fs.pathExists(path.join(opts.projectDir, '.opencode/hooks')), false)
})

test('全局 Codex Hooks 遵循配置目录，命令可执行且重复同步保留个人项', async t => {
  const opts = await fixture(t)
  await fs.outputJson(path.join(opts.sourceDir, 'hook-manifests/hooks.json'), [{ name: 'check.sh', event: 'PreToolUse', platforms: ['codex'], statusMessage: 'dwy：检查提交' }])
  const codexHome = path.join(opts.homeDir, "custom profile's codex")
  const personalCommand = "bash '/somewhere/hooks/check.sh'"
  await fs.outputJson(path.join(codexHome, 'hooks.json'), { hooks: { PreToolUse: [
    { matcher: 'Bash', hooks: [{ type: 'command', command: personalCommand }] },
  ] } })
  const options = { ...opts, scope: 'global', codexHome, selectedPlatforms: ['codex'], contentTypes: ['hooks'] }
  const operations = await syncAll(options)
  await syncAll(options)
  const config = await fs.readJson(path.join(codexHome, 'hooks.json'))
  const commands = config.hooks.PreToolUse.flatMap(item => item.hooks.map(hook => hook.command))
  assert.equal(commands.length, 2)
  assert.ok(commands.includes(personalCommand))
  const generated = commands.find(command => command !== personalCommand)
  assert.equal(config.hooks.PreToolUse.flatMap(item => item.hooks).find(hook => hook.command === generated).statusMessage, 'dwy：检查提交')
  assert.equal(execFileSync('bash', ['-c', generated], { encoding: 'utf8' }).trim(), 'hook')
  assert.equal(await fs.pathExists(path.join(opts.homeDir, '.codex')), false)
  assert.ok(operations.some(operation => operation.paths.includes(path.join(codexHome, 'hooks.json'))))
})

test('内置 Codex Hooks 在全局和项目注册中显示 dwy 功能描述', async () => {
  const manifests = await fs.readJson(new URL('../templates/ai-tools/hook-manifests/hooks.json', import.meta.url))
  const names = new Set(manifests.map(item => item.name))
  for (const global of [true, false]) {
    const config = buildCodexHooksJson(manifests, names, global, '/test/.codex')
    assert.deepEqual(config.hooks.PreToolUse.flatMap(group => group.hooks.map(hook => hook.statusMessage)), [
      'dwy：检查提交命令、AI 署名、临时测试代码和版本记录',
      'dwy：检查提交中的敏感信息',
    ])
  }
})

test('Hooks 清单包含平台不再支持的旧脚本，缺省 platforms 的脚本仍通用', async t => {
  const opts = await fixture(t)
  await fs.outputFile(path.join(opts.sourceDir, 'hooks/通用/claude-only.sh'), '#!/bin/sh\necho claude')
  await fs.outputJson(path.join(opts.sourceDir, 'hook-manifests/hooks.json'), [
    { name: 'check.sh', event: 'PreToolUse' },
    { name: 'claude-only.sh', event: 'PreToolUse', platforms: ['claude'] },
  ])
  const oldCodexHook = path.join(opts.projectDir, '.codex/hooks/claude-only.sh')
  await fs.outputFile(oldCodexHook, '# old platform support')
  const operations = await syncAll({ ...opts, contentTypes: ['hooks'] })
  assert.ok(operations.some(operation => operation.paths.includes(oldCodexHook)))
  assert.equal(await fs.pathExists(oldCodexHook), false)
  for (const platform of ['claude', 'codex']) {
    assert.equal(await fs.pathExists(path.join(opts.projectDir, `.${platform}/hooks/check.sh`)), true)
  }
})

test('用户主目录及其别名不能作为项目范围改写全局入口', async t => {
  const opts = await fixture(t)
  const global = path.join(opts.homeDir, '.claude/skills/sample/SKILL.md')
  await fs.outputFile(global, '# keep global')
  for (const projectDir of [opts.homeDir, path.join(opts.projectDir, 'home-alias')]) {
    if (projectDir !== opts.homeDir) await fs.symlink(opts.homeDir, projectDir, 'dir')
    await assert.rejects(syncAll({ ...opts, projectDir, selectedPlatforms: ['claude'], contentTypes: ['skills'] }), /主目录.*全局/)
    assert.equal(await fs.readFile(global, 'utf8'), '# keep global')
  }
})

test('从用户主目录别名执行全局同步，不把全局入口当作项目重复项删除', async t => {
  const opts = await fixture(t)
  await fs.outputFile(path.join(opts.homeDir, '.claude/skills/sample/SKILL.md'), '# existing global')
  const alias = path.join(opts.projectDir, 'home-alias')
  await fs.symlink(opts.homeDir, alias, 'dir')
  const operations = await syncAll({ ...opts, scope: 'global', projectDir: alias,
    selectedPlatforms: ['claude'], contentTypes: ['skills'] })
  assert.equal(operations.some(operation => operation.kind === 'remove-skill'), false)
  assert.equal(await fs.readFile(path.join(opts.homeDir, '.claude/skills/sample/SKILL.md'), 'utf8'), '# v1')
  await assert.rejects(migrateSkills({ ...opts, projectDir: alias }), /主目录.*全局/)
})
