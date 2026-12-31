import test from 'node:test'
import assert from 'node:assert/strict'
import os from 'node:os'
import path from 'node:path'
import fs from 'fs-extra'
import { discoverProjects, registerProjects } from '../src/project-registry.js'

async function fixture(t) {
  const dir = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-registry-'))
  t.after(() => fs.remove(dir))
  const homeDir = path.join(dir, 'home'), workspace = path.join(dir, 'work')
  await fs.ensureDir(homeDir)
  await fs.ensureDir(workspace)
  const file = path.join(homeDir, '.dwy/projects.json')
  const state = project => path.join(project, '.dwy/sync-state.json')
  const managed = project => fs.outputJson(state(project), { platforms: { codex: { skills: [] } } })
  return { dir, homeDir, workspace, file, state, managed }
}

test('只读扫描多个工作区和嵌套项目，合并登记，后续发现移动和新增项目并保留失联记录', async t => {
  const { dir, homeDir, workspace, file, managed } = await fixture(t)
  const parent = path.join(workspace, 'parent'), nested = path.join(parent, 'nested')
  const other = path.join(dir, 'other'), moved = path.join(other, 'moved'), added = path.join(workspace, 'new')
  await managed(parent)
  await managed(nested)
  await fs.ensureDir(other)
  const workspaceRoots = [workspace, parent, other]
  const { projects } = await discoverProjects({ homeDir, workspaceRoots })
  assert.deepEqual(projects, [parent, nested])
  assert.deepEqual(await fs.readdir(homeDir), [])
  await registerProjects({ homeDir, projects, workspaceRoots })
  await fs.utimes(file, 1, 1)
  await registerProjects({ homeDir, projects: [nested], workspaceRoots: [workspace] })
  assert.equal((await fs.stat(file)).mtimeMs, 1000)
  await fs.rename(nested, moved)
  await managed(added)
  const found = await discoverProjects({ homeDir })
  assert.deepEqual(found.projects, [moved, added, parent])
  assert.equal(found.failed, false)
  assert.ok(found.warnings.some(message => message.includes(nested)))
  await registerProjects({ homeDir, projects: found.projects })
  assert.deepEqual((await fs.readJson(file)).projects, [moved, added, parent, nested])
})

test('登记锁冲突时明确失败，重试合并已有登记', async t => {
  const { homeDir, workspace, file, managed } = await fixture(t)
  const first = path.join(workspace, 'one'), second = path.join(workspace, 'two')
  await managed(first)
  await managed(second)
  await registerProjects({ homeDir, projects: [first] })
  await fs.writeFile(file + '.lock', '')
  await assert.rejects(registerProjects({ homeDir, projects: [second] }), /正在登记/)
  await fs.unlink(file + '.lock')
  await registerProjects({ homeDir, projects: [second] })
  assert.deepEqual((await fs.readJson(file)).projects, [first, second])
})

test('仅接受指向本人同名共享副本的项目入口，允许待清理的断链，忽略用户文件和依赖副本', async t => {
  const { dir, homeDir, workspace, file, managed } = await fixture(t)
  const personal = path.join(workspace, 'personal'), old = path.join(workspace, 'old')
  await fs.outputFile(path.join(personal, '.agents/skills/demo/SKILL.md'), 'personal')
  await fs.outputFile(path.join(personal, 'AGENTS.md'), 'personal')
  await fs.outputFile(path.join(personal, '.dwy'), 'legacy file')
  await fs.ensureDir(path.join(personal, '.claude/skills'))
  await fs.symlink(path.join(dir, 'foreign'), path.join(personal, '.claude/skills/foreign'), 'junction')
  await managed(homeDir)
  await registerProjects({ homeDir, projects: [personal, homeDir] })
  assert.equal(await fs.pathExists(file), false)
  await fs.ensureDir(path.join(old, '.opencode/skills'))
  await fs.symlink(path.join(homeDir, '.dwy/skills/demo'), path.join(old, '.opencode/skills/demo'), 'junction')
  for (const name of ['.git', '.cache', 'node_modules', 'vendor', 'build', 'dist', 'backups', 'templates']) {
    await managed(path.join(workspace, name, 'copy'))
  }
  const result = await discoverProjects({ homeDir, workspaceRoots: [workspace] })
  assert.deepEqual(result.projects, [old])
  assert.deepEqual(result.warnings, [])
})

test('拒绝越界、无效状态和危险目录，单个异常不影响其他项目', async t => {
  const { dir, homeDir, workspace, state, managed } = await fixture(t)
  const outside = path.join(dir, 'outside'), good = path.join(workspace, 'good')
  await managed(outside)
  await managed(good)
  await fs.ensureSymlink(outside, path.join(workspace, 'alias'), 'junction')
  await fs.ensureSymlink(path.join(outside, '.dwy'), path.join(workspace, 'escape/.dwy'), 'junction')
  await fs.ensureSymlink(state(outside), state(path.join(workspace, 'linked')), 'file')
  await fs.outputFile(state(path.join(workspace, 'broken')), '{')
  await fs.outputJson(state(path.join(workspace, 'unsafe')), { platforms: { codex: { skills: ['../bad'] } } })
  const result = await discoverProjects({ homeDir, workspaceRoots: [workspace] })
  assert.deepEqual(result.projects, [good])
  assert.equal(result.failed, true)
  for (const bad of ['escape', 'linked', 'broken', 'unsafe']) {
    assert.ok(result.warnings.some(message => message.includes(path.join(workspace, bad))))
  }
  for (const root of [homeDir, dir, path.parse(dir).root, path.join(workspace, 'alias')]) {
    await assert.rejects(discoverProjects({ homeDir, workspaceRoots: [root] }))
  }
})

test('已登记项目的祖先被换成链接后禁止越界，损坏的登记表不可覆盖', async t => {
  const { dir, homeDir, workspace, file, managed } = await fixture(t)
  const project = path.join(workspace, 'app'), moved = path.join(dir, 'moved')
  await managed(project)
  await registerProjects({ homeDir, projects: [project] })
  await fs.rename(workspace, moved)
  await fs.symlink(moved, workspace, 'junction')
  const result = await discoverProjects({ homeDir })
  assert.deepEqual(result.projects, [])
  assert.equal(result.failed, true)
  await fs.writeFile(file, '{}')
  await assert.rejects(registerProjects({ homeDir, projects: [path.join(moved, 'app')] }))
  assert.equal(await fs.readFile(file, 'utf8'), '{}')
})

test('空工作区单独保存，根目录失联后仍可恢复，系统别名不重复登记', async t => {
  const { homeDir, workspace, file, managed } = await fixture(t)
  await registerProjects({ homeDir, projects: [], workspaceRoots: [workspace] })
  await fs.remove(workspace)
  const absent = await discoverProjects({ homeDir })
  assert.equal(absent.failed, false)
  assert.ok(absent.warnings.some(warning => warning.includes(workspace)))
  const project = path.join(workspace, 'new')
  await managed(project)
  const realRoot = await fs.realpath(workspace)
  const found = await discoverProjects({ homeDir, workspaceRoots: [realRoot] })
  assert.deepEqual(found.projects, [project])
  assert.deepEqual(found.workspaceRoots, [workspace])
  await registerProjects({ homeDir, projects: [project, await fs.realpath(project)], workspaceRoots: [realRoot] })
  assert.deepEqual(await fs.readJson(file), { version: 1, projects: [project], workspaceRoots: [workspace] })
})
