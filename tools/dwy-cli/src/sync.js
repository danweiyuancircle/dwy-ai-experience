import fs from 'fs-extra'
import path from 'path'
import { isCancel } from '@clack/prompts'
import { tabMultiselect } from './tab-multiselect.js'
import { chalk } from './utils.js'
import { resolveTemplateSource } from './template-source.js'
import { linkSkill, ensureSharedSkills, removeSkillEntry } from './skill-store.js'

const CATEGORIES = [
  { key: 'skills', label: 'Skills' },
  { key: 'rules', label: 'Rules' },
]

const COPY_EXCLUDE_PATTERNS = [
  /(?:^|\/)\.venv(?:\/|$)/,
  /(?:^|\/)__pycache__(?:\/|$)/,
  /(?:^|\/)\.pytest_cache(?:\/|$)/,
  /(?:^|\/)\.ruff_cache(?:\/|$)/,
  /(?:^|\/)\.mypy_cache(?:\/|$)/,
  /(?:^|\/)node_modules(?:\/|$)/,
  /(?:^|\/)\.DS_Store$/,
  /\.pyc$/,
]

/** 只过滤模板内部缓存，避免 npm 安装路径中的 node_modules 导致整份模板被跳过。 */
export function copyFilter(sourceRoot) {
  return src => !COPY_EXCLUDE_PATTERNS.some(re => re.test(path.relative(sourceRoot, src)))
}

export function extractDescription(content) {
  const match = content.match(/^---\s*\n([\s\S]*?)\n---/)
  if (!match) return ''
  const lines = match[1].split('\n')
  let i = 0
  while (i < lines.length) {
    const kv = lines[i].match(/^([A-Za-z_][A-Za-z0-9_]*)\s*:\s*(.*)$/)
    if (!kv) { i++; continue }
    if (kv[1] === 'description') {
      const trimmed = kv[2].trim()
      if (trimmed === '>' || trimmed === '|') {
        i++
        const parts = []
        while (i < lines.length && (lines[i].startsWith('  ') || lines[i].trim() === '')) {
          parts.push(lines[i].trim())
          i++
        }
        return parts.filter(Boolean).join(' ')
      }
      return trimmed.replace(/^["']|["']$/g, '')
    }
    i++
  }
  return ''
}

function extractTitleLine(content) {
  const headingMatch = content.match(/^#\s+(.+)$/m)
  if (headingMatch) return headingMatch[1].trim()

  for (const line of content.split('\n')) {
    const trimmed = line.trim()
    if (!trimmed) continue
    if (trimmed.startsWith('# ')) return trimmed.slice(2).trim()
    if (trimmed.startsWith('//')) return trimmed.replace(/^\/\/\s*/, '').trim()
    if (trimmed.startsWith('#')) return trimmed.replace(/^#\s*/, '').trim()
    return trimmed
  }

  return ''
}

async function readEntryDescription(entryPath, fallback) {
  if (!await fs.pathExists(entryPath)) return fallback

  try {
    const stat = await fs.stat(entryPath)
    if (stat.isDirectory()) {
      const readmePath = path.join(entryPath, 'README.md')
      if (!await fs.pathExists(readmePath)) return fallback
      const readme = await fs.readFile(readmePath, 'utf-8')
      return extractDescription(readme) || extractTitleLine(readme) || fallback
    }

    const content = await fs.readFile(entryPath, 'utf-8')
    return extractDescription(content) || extractTitleLine(content) || fallback
  } catch {
    return fallback
  }
}

/** `_hidden` 仍按普通目录扫描，以保留旧 CLI 的同步与刷新兼容性。 */
export const HIDDEN_SKILL_CATEGORY = '_hidden'

export async function scanSkills(sourceDir) {
  const skillsDir = path.join(sourceDir, 'skills')
  if (!await fs.pathExists(skillsDir)) return []

  const skills = []
  for (const cat of await fs.readdir(skillsDir, { withFileTypes: true })) {
    if (!cat.isDirectory()) continue
    const catDir = path.join(skillsDir, cat.name)
    for (const entry of await fs.readdir(catDir, { withFileTypes: true })) {
      if (!entry.isDirectory()) continue
      const skillPath = path.join(catDir, entry.name)
      const skillMd = path.join(skillPath, 'SKILL.md')
      if (!await fs.pathExists(skillMd)) continue
      const content = await fs.readFile(skillMd, 'utf-8')
      skills.push({
        name: entry.name,
        description: extractDescription(content) || '（无描述）',
        category: cat.name,
        sourcePath: skillPath,
        type: 'skill',
      })
    }
  }
  return skills.sort((a, b) => a.name.localeCompare(b.name))
}

export async function scanRules(sourceDir) {
  const rulesDir = path.join(sourceDir, 'rules')
  if (!await fs.pathExists(rulesDir)) return []

  const rules = []
  for (const cat of await fs.readdir(rulesDir, { withFileTypes: true })) {
    if (!cat.isDirectory()) continue
    const catDir = path.join(rulesDir, cat.name)
    for (const entry of await fs.readdir(catDir, { withFileTypes: true })) {
      if (!entry.isFile() || !entry.name.endsWith('.md')) continue
      const rulePath = path.join(catDir, entry.name)
      const content = await fs.readFile(rulePath, 'utf-8')
      rules.push({
        name: entry.name,
        description: extractDescription(content) || '（无描述）',
        category: cat.name,
        sourcePath: rulePath,
        type: 'rule',
      })
    }
  }
  return rules.sort((a, b) => a.name.localeCompare(b.name))
}

export async function scanHooks(sourceDir) {
  const hooksDir = path.join(sourceDir, 'hooks')
  if (!await fs.pathExists(hooksDir)) return []

  const hooks = []
  for (const cat of await fs.readdir(hooksDir, { withFileTypes: true })) {
    if (!cat.isDirectory()) continue
    const catDir = path.join(hooksDir, cat.name)
    for (const entry of await fs.readdir(catDir, { withFileTypes: true })) {
      if (entry.name === '.gitkeep') continue
      const hookPath = path.join(catDir, entry.name)
      hooks.push({
        name: entry.name,
        description: await readEntryDescription(
          hookPath,
          entry.isDirectory() ? '钩子目录' : '钩子脚本',
        ),
        category: cat.name,
        sourcePath: hookPath,
        type: 'hook',
      })
    }
  }
  return hooks.sort((a, b) => a.name.localeCompare(b.name))
}

export async function loadHookManifests(sourceDir) {
  const manifestPath = path.join(sourceDir, 'hook-manifests', 'hooks.json')
  if (!await fs.pathExists(manifestPath)) return []
  return fs.readJson(manifestPath)
}

export async function readBaselineDoc(sourceDir) {
  const baselinePath = path.join(sourceDir, 'AGENTS.md')
  if (!await fs.pathExists(baselinePath)) return ''
  return fs.readFile(baselinePath, 'utf-8')
}

export async function scanExisting(projectTargetDir, typePlural) {
  const dir = path.join(projectTargetDir, typePlural)
  if (!await fs.pathExists(dir)) return new Set()
  const entries = await fs.readdir(dir)
  return new Set(entries.filter(name => name !== '.gitkeep' && name !== '.DS_Store'))
}

const ANDROID_STACKS = new Map([
  ['dwy-androidx', 'AndroidX'],
  ['dwy-android-support', 'Support'],
  ['dwy-android-compose', 'Compose'],
])

/**
 * 按模板分类生成 Tab。Android 技术栈只标在显示名中，勾选与同步仍使用原名。
 *
 * @param {Array<{ name: string, category?: string, description?: string }>} items
 * @param {'skills' | 'rules'} type
 */
export function buildCategoryTabs(items, type) {
  const groups = new Map()
  for (const item of items) {
    const category = item.category || '其他'
    if (!groups.has(category)) groups.set(category, [])
    groups.get(category).push({
      value: item.name,
      label: item.label || item.name,
      description: item.description,
      disabled: item.disabled,
      inherited: item.inherited,
      type,
    })
  }
  return [...groups.entries()]
    .sort(([a], [b]) => (type === 'skills' ? Number(a === HIDDEN_SKILL_CATEGORY) - Number(b === HIDDEN_SKILL_CATEGORY) : 0)
      || a.localeCompare(b, 'zh'))
    .map(([category, options]) => {
      options.sort((a, b) => a.label.localeCompare(b.label, 'zh'))
      if (type === 'skills' && category === 'Android') {
        const stacks = [...ANDROID_STACKS.keys()]
        options.sort((a, b) => stacks.indexOf(a.value) - stacks.indexOf(b.value))
        for (const option of options) {
          option.label = `[${ANDROID_STACKS.get(option.value) ?? '通用'}] ${option.label}`
        }
      }
      const label = type === 'skills' && category === HIDDEN_SKILL_CATEGORY ? '隐藏' : category
      return { id: category, label, options }
    })
}

/**
 * 只展开调用方点名的内容，Enter 进入下一类，不提供回退菜单。
 * 取消返回 null，调用方必须终止同步。
 *
 * @param {object} scans
 * @param {{ skills: Iterable<string>, rules: Iterable<string> }} existing
 * @param {{ skillsOnly?: boolean, types?: string[] }} [opts]
 */
export async function interactiveSelect(scans, existing, { skillsOnly = false, types } = {}) {
  const activeTypes = types || (skillsOnly ? ['skills'] : ['skills', 'rules', 'hooks'])
  const selected = { skills: [], rules: [], commands: [], hooks: activeTypes.includes('hooks') ? scans.hooks : [] }
  for (const { key, label } of CATEGORIES.filter(item => activeTypes.includes(item.key))) {
    const tabs = buildCategoryTabs(scans[key], key)
    const availableNames = new Set(scans[key].filter(item => !item.disabled).map(item => item.name))
    const names = await tabMultiselect({
      message: `选择 ${label}（取消已有勾选将移除当前范围的托管项）`,
      tabs,
      initialValues: [...existing[key]].filter(name => availableNames.has(name)),
      required: false,
      maxItems: 15,
    })
    if (isCancel(names)) return null
    const selectedNames = new Set(names)
    selected[key] = scans[key].filter(item => selectedNames.has(item.name))
  }
  return selected
}

export function logAction(label, color = 'green', prefix = '✓') {
  console.log(chalk[color](`  ${prefix} ${label}`))
}

async function copyItems(items, targetDir) {
  for (const item of items) {
    const dest = path.join(targetDir, item.type + 's', item.name)
    await linkSkill({ skill: item, dest, backupRoot: path.join(targetDir, '..', '.dwy', 'skill-backups') })
    logAction(`${item.type}s/${item.name}`)
  }
  return items.length
}

/** Claude 和 Codex 共用脚本安装逻辑，保留未变文件的时间戳。 */
export async function copyHooks(items, targetDir) {
  if (items.length === 0) return 0
  const hooksTargetDir = path.join(targetDir, 'hooks')
  await fs.ensureDir(hooksTargetDir)
  for (const hook of items) {
    if (!await fs.pathExists(hook.sourcePath)) {
      logAction(`hooks/${hook.name}`, 'yellow', '!')
      continue
    }
    const dest = path.join(hooksTargetDir, hook.name)
    if (await fs.pathExists(dest) && (await fs.readFile(dest)).equals(await fs.readFile(hook.sourcePath))) {
      if (((await fs.stat(dest)).mode & 0o777) !== 0o755) await fs.chmod(dest, 0o755)
      continue
    }
    await fs.copy(hook.sourcePath, dest, { overwrite: true, filter: copyFilter(hook.sourcePath) })
    if (!await fs.pathExists(dest)) {
      logAction(`hooks/${hook.name}`, 'yellow', '!')
      continue
    }
    await fs.chmod(dest, 0o755)
    logAction(`hooks/${hook.name}`)
  }
  return items.length
}

async function removeUnselected(typePlural, existingNames, selectedNames, templateNames, targetDir) {
  let count = 0
  for (const name of existingNames) {
    if (selectedNames.has(name)) continue
    // 项目独有(模板未提供过)的条目永不删除,保留用户自定义
    if (!templateNames.has(name)) continue
    const target = path.join(targetDir, typePlural, name)
    if (typePlural === 'skills') {
      await removeSkillEntry({ dest: target, backupRoot: path.join(targetDir, '..', '.dwy', 'skill-backups') })
    } else {
      await fs.remove(target)
    }
    logAction(`${typePlural}/${name}`, 'red', '×')
    count++
  }
  return count
}

/** 生成 Claude Hook 注册，继承检测和写入共用相同命令格式。 */
export function buildClaudeHooksSettings(manifests, selectedHookNames, global) {
  const grouped = new Map()

  for (const manifest of manifests) {
    if (!selectedHookNames.has(manifest.name)) continue
    if (manifest.platforms && !manifest.platforms.includes('claude')) continue

    const event = manifest.event || 'PreToolUse'
    const matcher = manifest.matcher || 'Bash'
    const key = `${event}::${matcher}`
    const hooks = grouped.get(key) || []
    hooks.push({
      type: 'command',
      command: `bash "${global ? '$HOME' : '$CLAUDE_PROJECT_DIR'}/.claude/hooks/${manifest.name}"`,
    })
    grouped.set(key, hooks)
  }

  if (grouped.size === 0) return {}

  const settings = { hooks: {} }
  for (const [key, hooks] of grouped.entries()) {
    const [event, matcher] = key.split('::')
    settings.hooks[event] ||= []
    settings.hooks[event].push({ matcher, hooks })
  }

  return settings
}

/** 仅识别完整的 dwy 生成命令，避免误删提到同名路径的个人命令。 */
export function isManagedClaudeHookCommand(command, managedHookNames) {
  if (typeof command !== 'string') return false
  return [...managedHookNames].some(name => [
    `bash "$HOME/.claude/hooks/${name}"`,
    `bash "$CLAUDE_PROJECT_DIR/.claude/hooks/${name}"`,
    `bash $CLAUDE_PROJECT_DIR/.claude/hooks/${name}`,
    `bash ~/.claude/hooks/${name}`,
  ].includes(command))
}

/** 替换指定托管 Hook 注册，保留其他命令及配置字段。 */
export function mergeClaudeHooks(existingHooks, generatedHooks, managedHookNames) {
  const merged = {}
  const sourceEvents = new Set([
    ...Object.keys(existingHooks || {}),
    ...Object.keys(generatedHooks || {}),
  ])

  for (const event of sourceEvents) {
    const kept = []

    for (const cfg of existingHooks?.[event] || []) {
      const remainingHooks = (cfg.hooks || []).filter(hook => !isManagedClaudeHookCommand(hook.command, managedHookNames))
      if (remainingHooks.length > 0) kept.push({ ...cfg, hooks: remainingHooks })
    }

    for (const cfg of generatedHooks?.[event] || []) kept.push(cfg)
    if (kept.length > 0) merged[event] = kept
  }

  return Object.keys(merged).length > 0 ? merged : undefined
}

async function syncSettings(sourceDir, targetDir, selectedHookNames, global, staleHookNames, managedHooks) {
  const settingsDest = path.join(targetDir, 'settings.json')
  const manifests = await loadHookManifests(sourceDir)
  const generatedSettings = buildClaudeHooksSettings(manifests, selectedHookNames, global)
  const managedHookNames = managedHooks ?? new Set(
    [...manifests.map(manifest => manifest.name), ...staleHookNames],
  )

  let merged
  let action
  if (await fs.pathExists(settingsDest)) {
    const existing = await fs.readJson(settingsDest)
    merged = { ...existing }
    for (const [key, value] of Object.entries(generatedSettings)) {
      if (key === 'hooks') continue
      if (key in merged && typeof merged[key] === 'object' && !Array.isArray(merged[key])
          && typeof value === 'object' && !Array.isArray(value)) {
        merged[key] = { ...merged[key], ...value }
      } else {
        merged[key] = value
      }
    }
    const nextHooks = mergeClaudeHooks(existing.hooks, generatedSettings.hooks, managedHookNames)
    if (nextHooks) merged.hooks = nextHooks
    else delete merged.hooks
    if (JSON.stringify(existing) === JSON.stringify(merged)) return 0
    action = 'merged'
  } else {
    merged = generatedSettings
    action = 'created'
  }

  await fs.writeJson(settingsDest, merged, { spaces: 2 })
  logAction(`settings.json — ${action}`)
  return 1
}

/** 获取已验证的远端模板；离线时使用缓存或随包版本。 */
export async function resolveSourceDir(options) {
  return resolveTemplateSource(options)
}

/** 同步 Claude Skills 与 Hooks；基线和项目 Rules 由总同步入口分别处理。 */
export async function syncClaude({
  sourceDir: sourceDirOverride,
  projectDir,
  global = false,
  selected,
  homeDir,
  sharedSkills,
  syncTypes = ['skills', 'rules', 'hooks'],
  staleRemovals = {},
  managedHooks,
} = {}) {
  const sourceDir = sourceDirOverride || await resolveSourceDir({ homeDir })
  if (!await fs.pathExists(sourceDir)) {
    throw new Error('ai-tools templates not found in repo')
  }

  console.log(chalk.blue('\nScanning available Claude configuration...\n'))
  const projectRoot = projectDir || process.cwd()
  const projectTargetDir = path.join(projectRoot, '.claude')

  const scans = {
    skills: await scanSkills(sourceDir),
    rules: await scanRules(sourceDir),
    hooks: await scanHooks(sourceDir),
  }
  const availableHooks = []
  for (const hook of scans.hooks) {
    if (await fs.pathExists(hook.sourcePath)) {
      availableHooks.push(hook)
    }
  }
  if (availableHooks.length < scans.hooks.length) {
    const missing = scans.hooks
      .filter(h => !availableHooks.includes(h))
      .map(h => h.name)
      .join('、')
    logAction(`hooks skipped: ${missing}`, 'yellow', '!')
  }
  scans.hooks = availableHooks
  console.log(chalk.yellow(`Found ${scans.skills.length} skills, ${scans.rules.length} rules, ${scans.hooks.length} hooks\n`))

  const existing = {
    skills: await scanExisting(projectTargetDir, 'skills'),
    rules: await scanExisting(projectTargetDir, 'rules'),
    hooks: await scanExisting(projectTargetDir, 'hooks'),
  }

  const selectedNames = key => new Set((selected[key] || []).map(item => item.name))
  const syncedSelection = {
    skills: scans.skills.filter(item => selectedNames('skills').has(item.name)),
    hooks: scans.hooks.filter(item => selectedNames('hooks').has(item.name)),
  }

  const selectedHookNames = new Set(syncedSelection.hooks.map(h => h.name))
  const approvedStaleSkills = staleRemovals.skills || new Set()
  const approvedStaleRules = staleRemovals.rules || new Set()
  const approvedStaleHooks = staleRemovals.hooks || new Set()

  console.log(chalk.blue(`\nSyncing to ${projectTargetDir}...\n`))
  await fs.ensureDir(projectTargetDir)

  let syncedCount = 0
  let removedCount = 0

  if (syncTypes.includes('skills')) {
    const skills = sharedSkills
      ? sharedSkills.filter(skill => selectedNames('skills').has(skill.name))
      : await ensureSharedSkills({ skills: syncedSelection.skills, homeDir })
    syncedCount += await copyItems(skills, projectTargetDir)
  }
  if (syncTypes.includes('hooks')) {
    syncedCount += await syncSettings(sourceDir, projectTargetDir, selectedHookNames, global, approvedStaleHooks, managedHooks)
    syncedCount += await copyHooks(syncedSelection.hooks, projectTargetDir)
  }

  const skillTemplateNames = new Set([...scans.skills.map(s => s.name), ...approvedStaleSkills])
  const ruleTemplateNames = new Set([...scans.rules.map(r => r.name), ...approvedStaleRules])
  const hookTemplateNames = managedHooks ?? new Set([...scans.hooks.map(h => h.name), ...approvedStaleHooks])
  if (syncTypes.includes('skills')) removedCount += await removeUnselected('skills', existing.skills, new Set(syncedSelection.skills.map(s => s.name)), skillTemplateNames, projectTargetDir)
  if (syncTypes.includes('rules')) removedCount += await removeUnselected('rules', existing.rules, new Set(), ruleTemplateNames, projectTargetDir)
  if (syncTypes.includes('hooks')) removedCount += await removeUnselected('hooks', existing.hooks, selectedHookNames, hookTemplateNames, projectTargetDir)

  console.log(chalk.blue(`\nDone! ${syncedCount} synced${removedCount > 0 ? `, ${removedCount} removed` : ''}.`))
  console.log(chalk.gray(`  Project config → ${projectTargetDir}`))
  console.log(chalk.gray(`  Hooks          → ${path.join(projectTargetDir, 'hooks')}`))
}
