import fs from 'fs-extra'
import path from 'node:path'
import { randomUUID } from 'node:crypto'
import { PROJECT_SKILL_DIR_BY_PLATFORM } from './sync-global-skills.js'
import { assertConfigPath, hasManagedHookConfig, hookConfigFile } from './sync-inheritance.js'
import { PLATFORM_SYNC_TYPES } from './sync-plan.js'

const skip = new Set([
  'node_modules', 'vendor', 'pods', 'build', 'dist', 'target', 'out', 'coverage', 'deriveddata',
  'cache', 'caches', 'venv', '__pycache__', 'backup', 'backups', 'skill-backups', 'templates',
])
const skillDirs = [...new Set(Object.values(PROJECT_SKILL_DIR_BY_PLATFORM).map(parts => path.join(...parts)))]
const absolute = value => typeof value === 'string' && path.isAbsolute(value) && !value.includes('\0')
const safeName = name => typeof name === 'string' && name && name !== '.' && name !== '..' && !/[\\/\0]/.test(name)

async function readRegistry(homeDir) {
  const file = path.join(homeDir, '.dwy/projects.json')
  await assertConfigPath(file, homeDir)
  if (!await fs.pathExists(file)) return { file, projects: [], workspaceRoots: [] }
  const data = await fs.readJson(file)
  if (data?.version !== 1 || ![data.projects, data.workspaceRoots].every(list => Array.isArray(list) && list.every(absolute))) {
    throw new Error(`项目登记表格式无效，保留原文件：${file}`)
  }
  return { file, projects: data.projects, workspaceRoots: data.workspaceRoots }
}

// macOS 的临时目录使用 /var 或 /tmp，系统将它们映射到 /private 下。
function physicalPath(dir) {
  return process.platform === 'darwin' && /^\/(var|tmp)(\/|$)/.test(dir) ? '/private' + dir : dir
}

const pathsByLocation = dirs => new Map(dirs.map(dir => [physicalPath(dir), dir]))

async function checkRoot(dir, homeDir) {
  const root = physicalPath(dir)
  if (!absolute(dir) || dir !== path.resolve(dir) || dir === path.parse(dir).root
    || root === physicalPath(homeDir) || physicalPath(homeDir).startsWith(root + path.sep)
    || dir.split(path.sep).some(part => skip.has(part.toLowerCase()) || ['.dwy', '.git', '.cache'].includes(part))) {
    throw new Error(`不安全的工作区或项目目录：${dir}`)
  }
  if (await fs.realpath(dir) !== root || !(await fs.lstat(dir)).isDirectory()) {
    throw new Error(`工作区或项目目录不能是链接或文件：${dir}`)
  }
}

/** 发现和直接刷新均只接受当前版本或无版本字段的旧平台记录。 */
export function validState(state) {
  if (!state?.platforms || (state.version !== undefined && state.version !== 1)) return false
  const platforms = Object.entries(state.platforms)
  return !Array.isArray(state.platforms) && typeof state.platforms === 'object' && platforms.every(([name, config]) =>
    Object.hasOwn(PLATFORM_SYNC_TYPES, name) && config && typeof config === 'object' && !Array.isArray(config)
    && ['skills', 'rules', 'commands', 'hooks'].every(key =>
      !(key in config) || (Array.isArray(config[key]) && config[key].every(safeName)))
    && (!('baseline' in config) || typeof config.baseline === 'boolean'))
}

async function isProject(dir, homeDir, entries, hookNames, codexHome) {
  const names = new Set(entries.filter(entry => entry.isDirectory() || entry.isSymbolicLink()).map(entry => entry.name))
  let managed = false
  if (names.has('.dwy')) {
    const state = path.join(dir, '.dwy/sync-state.json')
    await assertConfigPath(state, dir)
    if (await fs.pathExists(state)) {
      if (!(await fs.lstat(state)).isFile() || !validState(await fs.readJson(state))) {
        throw new Error(`同步状态无效：${state}`)
      }
      managed = true
    }
  }
  for (const relative of skillDirs) {
    if (!names.has(path.dirname(relative))) continue
    const root = path.join(dir, relative)
    await assertConfigPath(root, dir)
    if (managed || !await fs.pathExists(root)) continue
    for (const entry of await fs.readdir(root, { withFileTypes: true })) {
      if (!entry.isSymbolicLink()) continue
      // 旧名称的共享副本可能已被移除，断链仍是迁移依据。
      const target = path.resolve(root, await fs.readlink(path.join(root, entry.name)))
      if (physicalPath(target) === physicalPath(path.join(homeDir, '.dwy/skills', entry.name))) {
        await assertConfigPath(path.join(homeDir, '.dwy/skills', entry.name), homeDir)
        managed = true
        break
      }
    }
  }
  if (!managed && hookNames?.size) {
    for (const [platform, folder] of [['claude', '.claude'], ['codex', '.codex'], ['antigravity', '.agents']]) {
      if (!names.has(folder)) continue
      const root = path.join(dir, folder)
      const config = hookConfigFile(platform, root)
      if (!await fs.pathExists(config)) continue
      await assertConfigPath(config, dir)
      if (await hasManagedHookConfig(platform, root, hookNames, codexHome)) return true
    }
  }
  return managed
}

async function mergeRoots(registry, workspaceRoots, homeDir) {
  const roots = pathsByLocation(registry.workspaceRoots)
  for (const dir of workspaceRoots) {
    if (roots.has(physicalPath(dir))) continue
    await checkRoot(dir, homeDir)
    roots.set(physicalPath(dir), dir)
  }
  return [...roots.values()].sort()
}

/** 只读扫描登记的项目及指定工作区。失联目录只告警，损坏或不安全的项目同时标为失败。 */
export async function discoverProjects({ homeDir, workspaceRoots = [], hookNames, codexHome }) {
  const registry = await readRegistry(homeDir)
  const roots = await mergeRoots(registry, workspaceRoots, homeDir)
  const projects = [], visited = new Set(), warnings = []
  const registered = pathsByLocation(registry.projects)
  let failed = false
  async function visit(dir, recursive, top) {
    if (visited.has(physicalPath(dir))) return
    visited.add(physicalPath(dir))
    let entries
    try {
      if (top) await checkRoot(dir, homeDir)
      entries = await fs.readdir(dir, { withFileTypes: true })
      if (await isProject(dir, homeDir, entries, hookNames, codexHome)) projects.push(dir)
      else if (registered.has(physicalPath(dir))) warnings.push(`项目已无 DWY 托管记录，跳过：${dir}`)
    } catch (error) {
      if (error.code !== 'ENOENT') failed = true
      warnings.push(`跳过目录 ${dir}：${error.message}`)
    }
    if (!recursive || !entries) return
    for (const entry of entries) {
      if (!entry.isDirectory() || entry.name.startsWith('.') || skip.has(entry.name.toLowerCase())) continue
      await visit(path.join(dir, entry.name), true, false)
    }
  }
  for (const dir of roots) await visit(dir, true, true)
  for (const dir of registry.projects) await visit(dir, false, true)
  return { projects: projects.sort(), workspaceRoots: roots, warnings, failed }
}

/** 合并绝对路径并原子写入登记表。仅新增有效托管项目，保留暂时失联的旧记录。 */
export async function registerProjects({ homeDir, projects, workspaceRoots = [] }) {
  const registry = await readRegistry(homeDir)
  const roots = await mergeRoots(registry, workspaceRoots, homeDir)
  const registered = pathsByLocation(registry.projects)
  for (const dir of projects) {
    if (physicalPath(dir) === physicalPath(homeDir) || registered.has(physicalPath(dir))) continue
    await checkRoot(dir, homeDir)
    if (await isProject(dir, homeDir, await fs.readdir(dir, { withFileTypes: true }))) registered.set(physicalPath(dir), dir)
  }
  if (registered.size === registry.projects.length && roots.length === registry.workspaceRoots.length) return
  await fs.ensureDir(path.dirname(registry.file))
  const lock = registry.file + '.lock'
  const handle = await fs.open(lock, 'wx').catch(error => {
    if (error.code !== 'EEXIST') throw error
    throw new Error(`其他进程正在登记项目，请重试。若前次异常退出，请检查 ${lock}`)
  })
  const temp = registry.file + '.' + randomUUID()
  try {
    const latest = await readRegistry(homeDir)
    const merged = pathsByLocation([...registered.values(), ...latest.projects])
    const workspaces = pathsByLocation([...roots, ...latest.workspaceRoots])
    await fs.outputJson(temp, { version: 1, projects: [...merged.values()].sort(), workspaceRoots: [...workspaces.values()].sort() }, { spaces: 2, mode: 0o600 })
    await fs.rename(temp, registry.file)
  } finally {
    await fs.close(handle)
    await fs.unlink(lock)
    await fs.remove(temp)
  }
}
