import test from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { mkdtempSync, rmSync, writeFileSync, existsSync } from 'node:fs'
import { tmpdir } from 'node:os'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { scanSkills } from '../src/sync.js'
import { copySkillsToProjectPlatforms } from '../src/sync-global-skills.js'

const source = fileURLToPath(new URL('../templates/ai-tools', import.meta.url))
const script = path.join(source, 'skills/通用/dwy-git-commit/scripts/audit.mjs')

function fixture(t) {
  const root = mkdtempSync(path.join(tmpdir(), 'dwy git '))
  t.after(() => rmSync(root, { recursive: true, force: true }))
  const git = (...args) => execFileSync('git', args, { cwd: root, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim()
  git('init', '-b', 'trunk')
  git('config', 'user.name', 'Test')
  git('config', 'user.email', 'test@example.org')
  git('config', 'commit.gpgsign', 'false')
  git('commit', '--allow-empty', '-m', 'start')
  git('init', '--bare', '-b', 'trunk', '.git/remote.git')
  git('remote', 'add', 'origin', path.join(root, '.git/remote.git'))
  git('push', '-u', 'origin', 'trunk')
  const audit = (...args) => JSON.parse(execFileSync(process.execPath, [script, ...args], { cwd: root, encoding: 'utf8' }))
  return { root, git, audit }
}

test('使用远端主干区分同提交、同树、仅本地合入和未推送', t => {
  const { git, audit } = fixture(t)
  git('branch', 'done')
  git('push', 'origin', 'done')
  git('switch', '-c', 'topic')
  git('commit', '--allow-empty', '-m', 'different history')
  git('branch', '-f', 'trunk')
  const before = git('show-ref')
  const result = audit()
  assert.equal(result.base, 'origin/trunk')
  assert.equal(result.local.done.state, 'same-head')
  assert.equal(result.remote.done.state, 'same-head')
  assert.equal(result.local.topic.state, 'same-tree')
  assert.equal(result.local.topic.inLocalBase, true)
  assert.equal(result.local.topic.pushed, false)
  assert.equal(git('show-ref'), before)
  assert.deepEqual(Object.keys(audit('--quick').local), ['topic'])
})

test('检查带空格的工作树、暂存、未跟踪、stash、游离提交和失效目录', t => {
  const { root, git, audit } = fixture(t)
  writeFileSync(path.join(root, 'note'), 'draft')
  git('stash', 'push', '-u', '-m', 'unfinished')
  const dir = path.join(root, '.git', 'my tree')
  git('worktree', 'add', '-b', 'work', dir)
  writeFileSync(path.join(dir, 'note'), 'added')
  git('-C', dir, 'add', 'note')
  writeFileSync(path.join(dir, 'note'), 'changed')
  writeFileSync(path.join(dir, 'extra'), 'new')
  const detached = path.join(root, '.git', 'detached')
  git('worktree', 'add', '--detach', detached)
  git('-C', detached, 'commit', '--allow-empty', '-m', 'independent')
  const result = audit()
  assert.equal(result.stashes.length, 1)
  const work = result.worktrees.find(w => w.branch === 'work')
  assert.deepEqual(work.changes, { staged: 1, modified: 1, untracked: 1 })
  assert.equal(result.worktrees.find(w => w.detached).relation.ahead, 1)
  assert.equal(git('-C', dir, 'status', '--porcelain'), 'AM note\n?? extra')
  rmSync(detached, { recursive: true })
  assert.ok(audit().worktrees.some(w => w.prunable && !w.changes))
})

test('合并后轻量核对源分支，识别远端独有分支和同一工作树的进行中操作', t => {
  const { root, git, audit } = fixture(t)
  git('branch', 'integrated')
  git('push', 'origin', 'integrated', 'integrated:remote-only')
  git('commit', '--allow-empty', '-m', 'advance main')
  git('push', 'origin', 'trunk')
  const result = audit('--quick', '--source', 'integrated')
  assert.equal(result.local.integrated.state, 'merged')
  assert.equal(result.remote.integrated.state, 'merged')
  assert.equal(result.local.integrated.pushed, true)
  assert.equal(result.remote['remote-only'], undefined)
  assert.equal(audit().remote['remote-only'].state, 'merged')
  git('switch', '-c', 'draft')
  writeFileSync(path.join(root, 'shared'), 'draft')
  git('add', 'shared')
  git('commit', '-m', 'draft')
  git('switch', 'trunk')
  writeFileSync(path.join(root, 'shared'), 'trunk')
  git('add', 'shared')
  git('commit', '-m', 'trunk')
  assert.throws(() => git('merge', 'draft'))
  const conflict = audit('--quick', '--source', 'draft')
  assert.ok(conflict.worktrees[0].operations.includes('MERGE_HEAD'))
  assert.equal(conflict.local.draft.state, 'review')
})

test('远端失联不把缓存当成最新，非标准主干按明确指定识别', t => {
  const { git, audit } = fixture(t)
  git('remote', 'set-url', 'origin', './absent')
  const result = audit('--base', 'trunk')
  assert.equal(result.remoteVerified, false)
  assert.equal(result.base, null)
  git('remote', 'remove', 'origin')
  assert.equal(audit().base, null)
  assert.equal(audit('--base', 'trunk').base, 'trunk')
})

test('仅安装 dwy-git-commit 即可同步审计规则和脚本', async t => {
  const { root } = fixture(t)
  const skills = await scanSkills(source)
  assert.equal(skills.some(item => item.name === 'dwy-git-audit'), false)
  const skill = skills.find(item => item.name === 'dwy-git-commit')
  assert.ok(skill)
  await copySkillsToProjectPlatforms({ projectDir: root, homeDir: path.join(root, 'home'), platforms: ['codex'], skills: [skill] })
  const installed = path.join(root, '.agents/skills/dwy-git-commit')
  assert.ok(existsSync(path.join(installed, 'scripts/audit.mjs')))
  assert.ok(existsSync(path.join(installed, 'references/audit.md')))
  const publish = skills.find(item => item.name === 'dwy-publish')
  assert.equal(existsSync(path.join(publish.sourcePath, 'references/dwy-prod-branch.md')), false)
})
