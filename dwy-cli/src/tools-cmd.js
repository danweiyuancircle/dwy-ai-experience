import { readFile } from 'node:fs/promises'
import { buildInstallCommand } from './skills-install.js'
import { previewAndRun } from './skills-cmd.js'

const catalogUrl = 'https://raw.githubusercontent.com/danweiyuancircle/dwy-ai-experience/develop/third-party-tools.json'
const usage = '用法：dwy tools [--file <路径>] [list | install <id…>]'
const identifier = /^[a-zA-Z0-9][a-zA-Z0-9_.-]*$/
const githubRepo = /^[a-zA-Z0-9][a-zA-Z0-9-]*\/[a-zA-Z0-9_][a-zA-Z0-9_.-]*$/
const formula = /^[a-z0-9][a-z0-9_+@.-]*$/
// Windows 复用的安装器经 shell 启动，预览也应能作为字面参数复制。
const mcpAddress = /^https:\/\/[a-zA-Z0-9:/._~-]+$/

function isHttps(value) {
  if (typeof value !== 'string' || !/^https:\/\/[^\s\\]+$/.test(value) || /[\x00-\x1f\x7f-\x9f]/.test(value) || !URL.canParse(value)) {
    return false
  }
  const url = new URL(value)
  return !url.username && !url.password
}

function checkEntry(entry) {
  if (!entry || typeof entry.id !== 'string' || !identifier.test(entry.id) || !isHttps(entry.url)) {
    throw new Error('清单条目必须提供有效的 id 和 HTTPS url。')
  }
  if (entry.note !== undefined && (typeof entry.note !== 'string' || /[\x00-\x1f\x7f-\x9f]/.test(entry.note))) {
    throw new Error(`清单条目 ${entry.id} 的 note 必须是单行文本。`)
  }
  const { kind, source, skill } = entry
  if (kind === 'guide') return
  if (kind === 'skill' && typeof source === 'string' && githubRepo.test(source) && typeof skill === 'string' && identifier.test(skill)) return
  if (kind === 'codex-mcp' && typeof source === 'string' && mcpAddress.test(source) && isHttps(source)) return
  if (kind === 'brew' && typeof source === 'string' && formula.test(source)) return
  throw new Error(`清单条目 ${entry.id} 的 kind、source 或 skill 无效。`)
}

async function readCatalog(file, fetchFn) {
  let catalog
  try {
    if (file) {
      catalog = JSON.parse(await readFile(file, 'utf8'))
    } else {
      const response = await fetchFn(catalogUrl, { cache: 'no-store', signal: AbortSignal.timeout(10000) })
      if (!response.ok) throw new Error(`HTTP ${response.status}`)
      catalog = await response.json()
    }
  } catch (error) {
    throw new Error(`无法读取第三方工具清单 ${file || catalogUrl}：${error.message}`)
  }
  if (catalog?.version !== 1 || !Array.isArray(catalog.entries)) {
    throw new Error('第三方工具清单需要 version: 1 和 entries 数组。')
  }
  const entries = new Map()
  for (const entry of catalog.entries) {
    checkEntry(entry)
    if (entries.has(entry.id)) throw new Error(`第三方工具清单存在重复 id：${entry.id}`)
    entries.set(entry.id, entry)
  }
  return entries
}

function buildCommand(entry) {
  const { id, kind, source } = entry
  if (kind === 'skill') {
    return buildInstallCommand({ kind: 'skills-cli', source, skills: [entry.skill], agents: ['codex'] })
  }
  if (kind === 'codex-mcp') {
    return { cmd: 'codex', args: ['mcp', 'add', id, '--url', source], label: id }
  }
  return { cmd: 'brew', args: ['install', source], label: id }
}

/** 读取共享清单。安装仅处理用户点名的条目，并预览固定的安装命令。 */
export async function runToolsCommand(argv, { fetchFn = fetch, confirmFn, runCommand } = {}) {
  let file
  if (argv[0] === '--file') {
    file = argv[1]
    if (!file) throw new Error(usage)
    argv = argv.slice(2)
  }
  const [action = 'list', ...ids] = argv
  if (['help', '--help', '-h'].includes(action)) {
    console.log(usage)
    return
  }
  const listing = action === 'list' && ids.length === 0
  if (!listing && !(action === 'install' && ids.length && ids.every(id => identifier.test(id)))) throw new Error(usage)

  const catalog = await readCatalog(file, fetchFn)
  if (listing) {
    if (!catalog.size) console.log('第三方工具清单为空。')
    for (const entry of catalog.values()) {
      console.log(`${entry.id} [${entry.kind}] ${entry.note ?? ''}\n  ${entry.url}`)
    }
    return [...catalog.values()]
  }

  const commands = []
  const selected = [...new Set(ids)].map(id => {
    const entry = catalog.get(id)
    if (!entry) throw new Error(`清单没有该条目：${id}`)
    return entry
  })
  for (const entry of selected) {
    const { id } = entry
    console.log(`${id} ${entry.kind === 'guide' ? '按文档安装' : '安装说明'}：${entry.url}`)
    if (entry.kind !== 'guide') commands.push(buildCommand(entry))
  }
  if (!commands.length) return
  if (!confirmFn && !process.stdin.isTTY) throw new Error('安装需要在交互终端中确认。')
  return previewAndRun(commands, { confirmFn, runCommand })
}
