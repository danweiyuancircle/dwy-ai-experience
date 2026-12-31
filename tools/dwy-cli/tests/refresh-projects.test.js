import test from 'node:test'
import assert from 'node:assert/strict'
import os from 'node:os'
import path from 'node:path'
import fs from 'fs-extra'
import { spawnSync } from 'node:child_process'
import { syncAll, migrateSkills, refreshAll } from '../src/sync-all.js'

async function fixture(t) {
  const dir = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-projects-'))
  t.after(() => fs.remove(dir))
  const homeDir = path.join(dir, 'home'), sourceDir = path.join(dir, 'templates')
  const workspace = path.join(dir, 'work'), projectDir = path.join(workspace, 'app')
  const codexHome = path.join(homeDir, '.codex')
  const options = { homeDir, sourceDir, codexHome, projectDir }
  await fs.ensureDir(homeDir)
  await fs.ensureDir(projectDir)
  const skill = name => path.join(sourceDir, 'skills/group', name)
  const entry = (root, name) => path.join(root, '.agents/skills', name)
  const state = root => path.join(root, '.dwy/sync-state.json')
  const manifest = path.join(sourceDir, 'skill-migrations.json')
  const register = (root, names) => fs.outputJson(state(root), { platforms: { codex: { skills: names } } })
  const run = (...args) => spawnSync(process.execPath, [path.resolve(import.meta.dirname, '../bin/index.js'), 'refresh', ...args], {
    cwd: homeDir, encoding: 'utf8', env: { ...process.env, HOME: homeDir, USERPROFILE: homeDir, CODEX_HOME: codexHome,
      DWY_HOME: path.join(homeDir, '.dwy'), DWY_TEMPLATE_SOURCE_DIR: sourceDir },
  })
  await fs.outputFile(path.join(skill('new'), 'SKILL.md'), '# new')
  return { options, homeDir, workspace, projectDir, skill, entry, state, register, manifest, run }
}

test('首次预览不落盘，跨项目迁移支持链式改名、合并和拆分，后续自动发现新增项目', async t => {
  const { homeDir, workspace, projectDir, skill, entry, state, register, manifest, run } = await fixture(t)
  await fs.outputJson(manifest, { old: ['middle'], middle: ['new', 'split'], another: ['new'] })
  await fs.outputFile(path.join(skill('split'), 'SKILL.md'), '# split')
  await register(projectDir, ['old', 'another'])
  await fs.ensureDir(path.dirname(entry(projectDir, 'old')))
  await fs.symlink(path.join(homeDir, '.dwy/skills/old'), entry(projectDir, 'old'), 'junction')
  const preview = run('--workspace', workspace, '--dry-run')
  assert.equal(preview.status, 0, preview.stderr)
  assert.ok(preview.stdout.includes(entry(projectDir, 'split')))
  assert.deepEqual(await fs.readdir(homeDir), [])
  assert.deepEqual((await fs.readJson(state(projectDir))).platforms.codex.skills, ['old', 'another'])
  assert.equal(await fs.pathExists(entry(projectDir, 'new')), false)
  const refresh = run('--workspace', workspace)
  assert.equal(refresh.status, 0, refresh.stderr)
  await assert.rejects(fs.lstat(entry(projectDir, 'old')), { code: 'ENOENT' })
  assert.deepEqual((await fs.readJson(state(projectDir))).platforms.codex.skills, ['new', 'split'])
  const other = path.join(workspace, 'group', 'second')
  await register(other, ['another'])
  assert.equal(run('--current').status, 0)
  assert.equal(await fs.pathExists(entry(other, 'new')), false)
  assert.equal(run().status, 0)
  assert.equal(await fs.readFile(path.join(entry(other, 'new'), 'SKILL.md'), 'utf8'), '# new')
  assert.equal(await fs.pathExists(entry(other, 'split')), false)
  assert.doesNotMatch(run().stdout, /^  (新增|更新|移除) /m)
})

test('项目 sync 和 migrate 后自动登记，单项失败不阻挡其他项目，保留待迁移共享副本', async t => {
  const { options, homeDir, projectDir, workspace, entry, state, run, skill, manifest } = await fixture(t)
  await fs.outputFile(path.join(skill('old'), 'SKILL.md'), '# old')
  const bad = path.join(workspace, 'broken')
  await fs.outputFile(path.join(entry(bad, 'old'), 'SKILL.md'), '# old')
  await migrateSkills({ ...options, projectDir: bad })
  await syncAll({ ...options, scope: 'project', selectedPlatforms: ['codex'], selected: { skills: [{ name: 'old' }] } })
  await fs.remove(skill('old'))
  await fs.outputJson(manifest, { old: ['new'] })
  await fs.outputFile(path.join(bad, '.codex/hooks.json'), '{')
  await fs.outputJson(state(bad), { platforms: { codex: { skills: ['old'], hooks: ['check.sh'] } } })
  await fs.outputFile(path.join(options.sourceDir, 'hooks/group/check.sh'), '# check')
  await fs.outputJson(path.join(options.sourceDir, 'hook-manifests/hooks.json'), [{ name: 'check.sh', event: 'Stop' }])
  const result = run()
  assert.equal(result.status, 1)
  assert.ok(result.stderr.includes(bad))
  assert.ok(await fs.pathExists(entry(projectDir, 'new')))
  assert.ok(await fs.pathExists(path.join(homeDir, '.dwy/skills/old')))
  await fs.remove(path.join(bad, '.codex/hooks.json'))
  assert.equal(run().status, 0)
  assert.ok(await fs.pathExists(entry(bad, 'new')))
  assert.equal(await fs.pathExists(path.join(homeDir, '.dwy/skills/old')), false)
})

test('当前项目与工作区发现均拒绝降级未知版本同步记录', async t => {
  const { options, workspace, projectDir, state, manifest } = await fixture(t)
  const future = { version: 2, platforms: { codex: { skills: ['old'] } } }
  await fs.outputJson(state(projectDir), future)
  await fs.outputJson(manifest, { old: ['new'] })
  for (const scope of [{ current: true }, { workspaceRoots: [workspace] }]) {
    await assert.rejects(refreshAll({ ...options, ...scope }), /同步状态无效/)
    assert.deepEqual(await fs.readJson(state(projectDir)), future)
  }
})

test('拒绝迁移环与缺失目标，保留原记录和旧链接', async t => {
  const { workspace, projectDir, state, register, run, manifest } = await fixture(t)
  await register(projectDir, ['old'])
  for (const map of [{ old: ['next'], next: ['old'] }, { old: ['missing'] }]) {
    await fs.outputJson(manifest, map)
    assert.equal(run('--workspace', workspace).status, 1)
    assert.deepEqual((await fs.readJson(state(projectDir))).platforms.codex.skills, ['old'])
  }
})

test('不接管其他项目的同名个人目录，不修改其规则和规范', async t => {
  const { workspace, projectDir, register, entry, run, options } = await fixture(t)
  await register(projectDir, [])
  const personal = path.join(entry(projectDir, 'new'), 'SKILL.md')
  await fs.outputFile(personal, '# mine')
  await fs.outputFile(path.join(options.sourceDir, 'AGENTS.md'), 'baseline')
  const original = '<!-- DWY-BASELINE:START -->\nkeep\n<!-- DWY-BASELINE:END -->'
  await fs.outputFile(path.join(projectDir, 'AGENTS.md'), original)
  const result = run('--workspace', workspace)
  assert.equal(result.status, 0, result.stderr)
  assert.equal(await fs.readFile(personal, 'utf8'), '# mine')
  assert.equal(await fs.readFile(path.join(projectDir, 'AGENTS.md'), 'utf8'), original)
})

test('工作区只有孤立的错误 Hook 注册时清除该项，保留个人命令且不补装脚本', async t => {
  const { workspace, projectDir, run, options } = await fixture(t)
  await fs.outputFile(path.join(options.sourceDir, 'hooks/Git/check.sh'), '# check')
  await fs.outputJson(path.join(options.sourceDir, 'hook-manifests/hooks.json'), [{ name: 'check.sh' }])
  const file = path.join(projectDir, '.codex/hooks.json')
  const mine = { type: 'command', command: 'echo mine' }
  const stale = { type: 'command', command: 'bash "$(git rev-parse --show-toplevel)/.codex/hooks/check.sh"' }
  await fs.outputJson(file, { hooks: { Stop: [{ hooks: [mine, stale] }] } })
  const result = run('--workspace', workspace)
  assert.equal(result.status, 0, result.stderr)
  assert.deepEqual((await fs.readJson(file)).hooks.Stop[0].hooks, [mine])
  assert.equal(await fs.pathExists(path.join(projectDir, '.codex/hooks/check.sh')), false)
})

test('全局改名后预览与执行均清理重复项目链接', async t => {
  const { homeDir, projectDir, workspace, entry, run, manifest, register } = await fixture(t)
  await register(homeDir, ['old'])
  await register(projectDir, ['new'])
  await fs.outputJson(manifest, { old: ['new'] })
  await fs.ensureDir(path.dirname(entry(projectDir, 'new')))
  await fs.symlink(path.join(homeDir, '.dwy/skills/new'), entry(projectDir, 'new'), 'junction')
  const preview = run('--workspace', workspace, '--dry-run')
  assert.equal(preview.status, 0, preview.stderr)
  assert.match(preview.stdout, /清理项目重复入口：new/)
  assert.equal(run('--workspace', workspace).status, 0)
  await assert.rejects(fs.lstat(entry(projectDir, 'new')), { code: 'ENOENT' })
  assert.ok(await fs.pathExists(entry(homeDir, 'new')))
})
