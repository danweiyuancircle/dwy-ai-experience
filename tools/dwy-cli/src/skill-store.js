import fs from 'fs-extra'
import os from 'node:os'
import path from 'node:path'
import { randomUUID } from 'node:crypto'
import { copyFilter, resolveSourceDir, scanSkills } from './sync.js'
import { chalk } from './utils.js'
import { snapshotRefreshPaths, reportRefreshChanges } from './refresh-changes.js'

function validateName(name) {
  if (!/^[\p{L}\p{N}_-]+$/u.test(name)) throw new Error(`无效 Skill 名称：${name}`)
}

async function readInstalledNames(homeDir) {
  const file = path.join(homeDir, '.dwy', 'skill-store.json')
  if (!await fs.pathExists(file)) return []
  const names = await fs.readJson(file)
  if (!Array.isArray(names) || names.some(name => typeof name !== 'string')) {
    throw new Error(`共享 Skills 清单格式无效：${file}`)
  }
  names.forEach(validateName)
  return names
}

/** 仅为缺失或损坏的 Skill 准备共享副本；已有有效内容只登记，不随入口同步刷新。 */
export async function ensureSharedSkills({ skills, homeDir = os.homedir() }) {
  const sources = []
  for (const skill of skills) {
    validateName(skill.name)
    const cached = path.join(homeDir, '.dwy', 'skills', skill.name)
    const stat = await fs.stat(path.join(cached, 'SKILL.md')).catch(error => {
      if (['ENOENT', 'ENOTDIR', 'ELOOP'].includes(error.code)) return null
      throw error
    })
    sources.push(stat?.isFile() ? { ...skill, sourcePath: cached } : skill)
  }
  return prepareSharedSkills({ skills: sources, homeDir })
}

/**
 * 将当前模板 Skills 准备到稳定用户目录，返回指向共享副本的条目。
 * 同一用户的刷新互斥；完整副本准备失败时不替换旧内容。外部 Skills 缓存不纳入本模块清单。
 */
export async function prepareSharedSkills({ skills, homeDir = os.homedir(), prune = false, retireNames }) {
  if (skills.length === 0 && !prune && !retireNames?.size) return []
  for (const skill of skills) {
    validateName(skill.name)
    if (!(await fs.stat(path.join(skill.sourcePath, 'SKILL.md'))).isFile()) {
      throw new Error(`Skill 缺少有效 SKILL.md：${skill.sourcePath}`)
    }
  }
  const root = path.join(homeDir, '.dwy')
  const store = path.join(root, 'skills')
  await fs.ensureDir(store)
  const lockPath = path.join(root, 'skill-store.lock')
  let lock
  try {
    lock = await fs.open(lockPath, 'wx')
  } catch (error) {
    if (error.code === 'EEXIST') throw new Error(`另一个进程正在刷新 Skills；若前次异常退出，请移除 ${lockPath} 后重试`)
    throw error
  }
  let staging
  let preserveStaging = false
  try {
    staging = await fs.mkdtemp(path.join(root, '.skills-'))
    const installed = new Set(await readInstalledNames(homeDir))
    const prepared = []
    const replacements = []
    for (const skill of skills) {
      const dest = path.join(store, skill.name)
      const next = path.join(staging, skill.name)
      if (path.resolve(skill.sourcePath) !== path.resolve(dest)) {
        await fs.copy(skill.sourcePath, next, { dereference: true, filter: copyFilter(skill.sourcePath) })
        replacements.push({ dest, next, old: path.join(staging, `${skill.name}.old`), saved: false, replaced: false })
      }
      installed.add(skill.name)
      prepared.push({ ...skill, sourcePath: dest })
    }
    if (prune || retireNames) {
      const current = new Set(skills.map(skill => skill.name))
      for (const name of installed) {
        if (current.has(name) || (retireNames && !retireNames.has(name))) continue
        const dest = path.join(store, name)
        await entryParent(dest, path.join(root, 'skill-backups'))
        replacements.push({ dest, old: path.join(staging, `${name}.old`), saved: false, replaced: false })
        installed.delete(name)
      }
    }
    const manifest = path.join(staging, 'skill-store.json')
    await fs.writeJson(manifest, [...installed].sort(), { spaces: 2 })
    try {
      for (const entry of replacements) {
        const existing = await fs.lstat(entry.dest).catch(error => {
          if (error.code === 'ENOENT') return null
          throw error
        })
        if (existing && (entry.next || existing.isDirectory())) {
          await fs.rename(entry.dest, entry.old)
          entry.saved = true
        }
        if (entry.next) {
          await fs.rename(entry.next, entry.dest)
          entry.replaced = true
        }
      }
      await fs.rename(manifest, path.join(root, 'skill-store.json'))
    } catch (error) {
      const errors = [error]
      for (const entry of [...replacements].reverse()) {
        try {
          if (entry.replaced) await fs.remove(entry.dest)
          if (entry.saved) await fs.rename(entry.old, entry.dest)
        } catch (restoreError) {
          errors.push(restoreError)
        }
      }
      if (errors.length > 1) {
        preserveStaging = true
        throw new AggregateError(errors, `刷新失败且自动恢复未完成，旧副本保留在 ${staging}`)
      }
      throw error
    }
    return prepared
  } finally {
    try {
      if (staging && !preserveStaging) await fs.remove(staging)
    } finally {
      await fs.close(lock)
      await fs.remove(lockPath)
    }
  }
}

async function entryParent(dest, backupRoot) {
  const parent = await fs.realpath(path.dirname(dest))
  const boundary = path.resolve(backupRoot, '..', '..')
  const realBoundary = await fs.realpath(boundary)
  const expected = path.join(realBoundary, path.relative(boundary, path.dirname(dest)))
  if (parent !== expected) throw new Error(`Skills 根目录链接指向外部位置，保留原入口，不修改目标：${path.dirname(dest)}`)
  return parent
}

/**
 * 清理托管入口：真实目录移到备份根，软链接仅移除入口，不遍历其目标。
 * 返回真实目录的备份路径；入口不存在或原为链接时返回 null。
 */
export async function removeSkillEntry({ dest, backupRoot }) {
  const stat = await fs.lstat(dest).catch(error => {
    if (error.code === 'ENOENT') return null
    throw error
  })
  if (!stat) return null
  await entryParent(dest, backupRoot)
  if (stat.isSymbolicLink()) {
    await fs.unlink(dest)
    return null
  }
  await fs.ensureDir(backupRoot)
  const backup = path.join(backupRoot, `${path.basename(dest)}-${randomUUID()}`)
  await fs.rename(dest, backup)
  console.log(chalk.gray(`已备份 ${dest} → ${backup}`))
  return backup
}

/** 将整个 Skill 目录链接到共享副本；原真实目录先备份，链接失败时恢复原入口。 */
export async function linkSkill({ skill, dest, backupRoot }) {
  if (!(await fs.stat(path.join(skill.sourcePath, 'SKILL.md'))).isFile()) {
    throw new Error(`Skill 缺少有效 SKILL.md：${skill.sourcePath}`)
  }
  await fs.ensureDir(path.dirname(dest))
  const actualParent = await fs.realpath(path.dirname(dest))
  // 整个全局 skills 根可能已链接到共享目录；此时入口就是源目录，不能把它再改为自链。
  if (path.join(actualParent, path.basename(dest)) === await fs.realpath(skill.sourcePath)) return null
  await entryParent(dest, backupRoot)
  const stat = await fs.lstat(dest).catch(error => {
    if (error.code === 'ENOENT') return null
    throw error
  })
  const previousLink = stat?.isSymbolicLink() ? await fs.readlink(dest) : null
  if (previousLink && path.resolve(path.dirname(dest), previousLink) === path.resolve(skill.sourcePath)) return null
  const temporary = path.join(path.dirname(dest), `.${path.basename(dest)}.link-${randomUUID()}`)
  await fs.symlink(path.resolve(skill.sourcePath), temporary, process.platform === 'win32' ? 'junction' : 'dir')
  let backup
  try {
    backup = await removeSkillEntry({ dest, backupRoot })
    try {
      await fs.rename(temporary, dest)
    } catch (error) {
      if (backup) await fs.rename(backup, dest)
      else if (previousLink) await fs.symlink(previousLink, dest, process.platform === 'win32' ? 'junction' : 'dir')
      throw error
    }
    return backup
  } finally {
    await fs.remove(temporary)
  }
}

/** 刷新共享副本；仅在来源明确时清理清单内已从模板移除的副本。 */
export async function refreshSharedSkills({ sourceDir, homeDir = os.homedir(), prune = true, deferPrune = false, dryRun = false } = {}) {
  sourceDir ||= await resolveSourceDir({ homeDir, onFallback: () => { prune = false } })
  prune &&= await fs.pathExists(path.join(sourceDir, 'skills'))
  const names = await readInstalledNames(homeDir)
  const scans = await scanSkills(sourceDir)
  const updated = scans.map(skill => skill.name)
  const available = new Set(updated)
  const retired = prune ? names.filter(name => !available.has(name)) : []
  const store = path.join(homeDir, '.dwy', 'skills')
  const paths = [...updated, ...retired].map(name => path.join(store, name))
  const before = await snapshotRefreshPaths(paths)
  const sources = await snapshotRefreshPaths(scans.map(skill => skill.sourcePath))
  const after = new Map(before)
  const changed = scans.filter(skill => {
    const dest = path.join(store, skill.name)
    after.set(dest, sources.get(skill.sourcePath))
    return !names.includes(skill.name) || after.get(dest) !== before.get(dest)
  })
  if (dryRun) {
    if (!deferPrune) for (const name of retired) after.set(path.join(store, name), null)
    reportRefreshChanges('预览共享 Skills', before, after)
  } else {
    await prepareSharedSkills({ skills: changed, homeDir, retireNames: deferPrune ? undefined : new Set(retired) })
    const actual = await snapshotRefreshPaths(paths)
    reportRefreshChanges('共享 Skills', before, actual)
    for (const [dest, value] of actual) after.set(dest, value)
  }
  const retiredCopies = new Map(retired.map(name => [name, before.get(path.join(store, name))]))
  const removed = retired.filter(name => retiredCopies.get(name) && after.get(path.join(store, name)) === null)
  return { updated, removed, retiredCopies }
}
