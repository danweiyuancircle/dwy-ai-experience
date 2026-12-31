import test from 'node:test'
import assert from 'node:assert/strict'
import fs from 'fs-extra'
import os from 'node:os'
import path from 'node:path'
import { refreshAll, syncAll } from '../src/sync-all.js'

async function fixture(t) {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-refresh-hooks-'))
  t.after(() => fs.remove(root))
  const sourceDir = path.join(root, 'templates'), projectDir = path.join(root, 'project'), homeDir = path.join(root, 'home')
  await fs.ensureDir(projectDir)
  await fs.ensureDir(homeDir)
  await fs.ensureDir(path.join(sourceDir, 'skills'))
  await fs.outputFile(path.join(sourceDir, 'hooks/Git/check.sh'), '# template')
  await fs.outputJson(path.join(sourceDir, 'hook-manifests/hooks.json'), [{ name: 'check.sh' }])
  return { sourceDir, projectDir, homeDir, codexHome: path.join(homeDir, 'custom-codex') }
}

const command = command => ({ type: 'command', command })

test('重复刷新未变化的项目不重写 Hook 脚本和注册', async t => {
  const opts = await fixture(t)
  await syncAll({ ...opts, selectedPlatforms: ['codex', 'claude', 'antigravity'], contentTypes: ['hooks'], selected: {} })
  const files = ['.codex/hooks.json', '.claude/settings.json', '.agents/hooks.json',
    '.codex/hooks/check.sh', '.claude/hooks/check.sh', '.agents/hooks/check.sh'].map(name => path.join(opts.projectDir, name))
  for (const file of files) await fs.utimes(file, 1, 1)
  await refreshAll(opts)
  for (const file of files) assert.equal((await fs.stat(file)).mtimeMs, 1000, file)
})

test('refresh 清除无脚本、无启用记录的托管注册和错误全局路径，保留个人及第三方配置', async t => {
  const opts = await fixture(t)
  const file = path.join(opts.projectDir, '.codex/hooks.json')
  const personal = [command("bash '/personal/hooks/check.sh'"), command('bash "$HOME/.codex/hooks/check.sh" && echo mine')]
  const stale = command('bash "$(git rev-parse --show-toplevel)/.codex/hooks/check.sh"')
  const wrong = command(`bash '${opts.codexHome}/hooks/check.sh'`)
  await fs.outputJson(file, { version: 1, hooks: { PostToolUse: [{ matcher: 'Other', hooks: [stale, stale, wrong, ...personal] }] } })
  await refreshAll(opts)
  assert.deepEqual(await fs.readJson(file), { version: 1, hooks: { PostToolUse: [{ matcher: 'Other', hooks: personal }] } })
  assert.equal(await fs.pathExists(path.join(opts.projectDir, '.codex/hooks/check.sh')), false)
  assert.equal(await fs.pathExists(path.join(opts.projectDir, '.dwy/sync-state.json')), false)
})

test('refresh 更新已启用 Hook 时不会启用、删除或覆盖同名个人脚本', async t => {
  const opts = await fixture(t)
  await syncAll({ ...opts, selectedPlatforms: ['codex', 'claude'], contentTypes: ['hooks'], selected: {} })
  await fs.outputFile(path.join(opts.sourceDir, 'hooks/Git/other.sh'), '# new hook')
  await fs.outputJson(path.join(opts.sourceDir, 'hook-manifests/hooks.json'), [{ name: 'check.sh' }, { name: 'other.sh' }])
  for (const dir of ['.codex', '.claude']) await fs.outputFile(path.join(opts.projectDir, dir, 'hooks/other.sh'), '# mine')
  await refreshAll(opts)
  for (const [dir, file] of [['.codex', 'hooks.json'], ['.claude', 'settings.json']]) {
    assert.equal(await fs.readFile(path.join(opts.projectDir, dir, 'hooks/other.sh'), 'utf8'), '# mine')
    assert.doesNotMatch(await fs.readFile(path.join(opts.projectDir, dir, file), 'utf8'), /other\.sh/)
  }
})

test('refresh 处理仅清理的下架 Hook，移除原脚本、注册和启用记录', async t => {
  const opts = await fixture(t)
  await syncAll({ ...opts, selectedPlatforms: ['claude'], contentTypes: ['hooks'], selected: {} })
  await fs.remove(path.join(opts.sourceDir, 'hooks/Git/check.sh'))
  await fs.outputJson(path.join(opts.sourceDir, 'hook-manifests/hooks.json'), [])
  await refreshAll(opts)
  assert.equal(await fs.pathExists(path.join(opts.projectDir, '.claude/hooks/check.sh')), false)
  assert.equal(await fs.pathExists(path.join(opts.projectDir, '.claude/settings.json')), false)
  assert.deepEqual((await fs.readJson(path.join(opts.projectDir, '.dwy/sync-state.json'))).platforms.claude.hooks, [])
})

test('refresh 不将缺失的 Hook 清单视为已下架全部检查', async t => {
  const opts = await fixture(t)
  await syncAll({ ...opts, selectedPlatforms: ['codex'], contentTypes: ['hooks'], selected: {} })
  const file = path.join(opts.projectDir, '.codex/hooks.json')
  const before = await fs.readJson(file)
  await fs.remove(path.join(opts.sourceDir, 'hook-manifests/hooks.json'))
  await refreshAll(opts)
  assert.deepEqual(await fs.readJson(file), before)
  assert.equal(await fs.pathExists(path.join(opts.projectDir, '.codex/hooks/check.sh')), true)
})

test('refresh 迁移合并的提交检查，修复错误事件与重复命令，保留未启用的新检查', async t => {
  const opts = await fixture(t)
  const old = 'pre-git-commit-backtick-check.sh', merged = 'pre-git-commit-check.sh'
  await fs.outputFile(path.join(opts.sourceDir, 'hooks/Git', merged), '# merged')
  await fs.outputJson(path.join(opts.sourceDir, 'hook-manifests/hooks.json'), [{ name: 'check.sh' }, { name: merged }])
  const dir = path.join(opts.projectDir, '.claude'), file = path.join(dir, 'settings.json')
  const legacy = command(`bash "$CLAUDE_PROJECT_DIR/.claude/hooks/${old}"`)
  await fs.outputFile(path.join(dir, 'hooks', old), '# old')
  await fs.outputJson(file, { hooks: { Stop: [{ matcher: 'Other', hooks: [legacy, legacy] }] } })
  await refreshAll(opts)
  assert.equal(await fs.pathExists(path.join(dir, 'hooks', old)), false)
  assert.deepEqual(await fs.readdir(path.join(dir, 'hooks')), [merged])
  assert.deepEqual((await fs.readJson(file)).hooks, {
    PreToolUse: [{ matcher: 'Bash', hooks: [command(`bash "$CLAUDE_PROJECT_DIR/.claude/hooks/${merged}"`)] }],
  })
})

test('refresh 清理移动项目后失效的 Antigravity 注册，只清理符合 dwy 格式的组', async t => {
  const opts = await fixture(t)
  const file = path.join(opts.projectDir, '.agents/hooks.json')
  const personal = { PreToolUse: [{ matcher: 'run_command', hooks: [command('bash /personal/check.sh')] }] }
  const orphan = { PreToolUse: [{ matcher: 'run_command', hooks: [{ ...command("bash '/old/project/.agents/hooks/check.sh'"), timeout: 30 }] }] }
  await fs.outputJson(file, { 'dwy-check.sh': orphan, personal })
  await refreshAll(opts)
  assert.deepEqual(await fs.readJson(file), { personal })
})

test('refresh 从其他目录清理已登记项目的重复 Hook，预览不落盘，禁用的配置保持原样', async t => {
  const opts = await fixture(t)
  const elsewhere = path.join(opts.homeDir, 'other')
  await fs.ensureDir(elsewhere)
  const sync = { ...opts, selectedPlatforms: ['claude', 'codex'], contentTypes: ['hooks'], selected: {} }
  await syncAll(sync)
  await syncAll({ ...sync, scope: 'global', projectDir: elsewhere })
  const claude = path.join(opts.projectDir, '.claude/settings.json')
  const codex = path.join(opts.projectDir, '.codex/hooks.json')
  const disabled = { ...await fs.readJson(claude), disableAllHooks: true }
  await fs.writeJson(claude, disabled)
  await refreshAll({ ...opts, projectDir: elsewhere, dryRun: true })
  assert.equal(await fs.pathExists(codex), true)
  await refreshAll({ ...opts, projectDir: elsewhere })
  assert.equal(await fs.pathExists(codex), false)
  assert.equal(await fs.pathExists(path.join(opts.projectDir, '.codex/hooks/check.sh')), false)
  assert.deepEqual(await fs.readJson(claude), disabled)
  assert.equal(await fs.pathExists(path.join(opts.projectDir, '.claude/hooks/check.sh')), true)
  assert.equal(await fs.pathExists(path.join(opts.codexHome, 'hooks/check.sh')), true)
})

test('合并目标有个人脚本或退役脚本已被目录替换时拒绝覆盖和递归删除', async t => {
  const opts = await fixture(t)
  const old = 'pre-git-commit-backtick-check.sh', merged = 'pre-git-commit-check.sh'
  const scripts = path.join(opts.projectDir, '.codex/hooks')
  const state = path.join(opts.projectDir, '.dwy/sync-state.json')
  await fs.outputJson(state, { platforms: { codex: { hooks: [old] } } })
  await fs.outputFile(path.join(opts.sourceDir, 'hooks/Git', merged), '# template')
  await fs.outputJson(path.join(opts.sourceDir, 'hook-manifests/hooks.json'), [{ name: merged }])
  await fs.outputFile(path.join(scripts, merged), '# personal')
  await assert.rejects(refreshAll(opts), /冲突/)
  assert.equal(await fs.readFile(path.join(scripts, merged), 'utf8'), '# personal')
  await fs.remove(path.join(scripts, merged))
  await fs.outputFile(path.join(scripts, old, 'keep'), 'preserve')
  await assert.rejects(refreshAll(opts), /普通文件/)
  assert.equal(await fs.readFile(path.join(scripts, old, 'keep'), 'utf8'), 'preserve')
})
