import { spawnSync } from 'node:child_process'
import { existsSync, realpathSync } from 'node:fs'
import { parseArgs } from 'node:util'

const { values: options } = parseArgs({ options: {
  base: { type: 'string' }, remote: { type: 'string' },
  quick: { type: 'boolean' }, source: { type: 'string' },
} })

// 禁止状态查询刷新索引，部分克隆缺对象时留给使用者核实。
function git(args, cwd = process.cwd(), optional = false) {
  const result = spawnSync('git', ['--no-optional-locks', ...args], {
    cwd, encoding: 'utf8', timeout: 30000, maxBuffer: 64 * 1024 * 1024,
    env: { ...process.env, GIT_TERMINAL_PROMPT: '0', GIT_NO_LAZY_FETCH: '1' },
  })
  if (result.status === 0) return result.stdout.replace(/\n$/, '')
  if (optional) return null
  throw new Error('Git 检查失败：' + args[0] + '，请核对仓库、权限和连接')
}

const lines = text => text.split('\n').filter(Boolean)
const root = realpathSync(git(['rev-parse', '--show-toplevel']))
const remotes = lines(git(['remote']))
const target = options.remote ?? (remotes.length === 1 ? remotes[0] : null)
if (target && !remotes.includes(target)) throw new Error('请指定已有的远端名称')
const refs = lines(git(['for-each-ref', '--format=%(refname) %(objectname) %(upstream)', 'refs/heads', 'refs/remotes']))
const local = new Map()
const tracking = new Map()
const upstream = new Map()
for (const line of refs) {
  const [ref, oid, up] = line.split(' ')
  if (ref.startsWith('refs/heads/')) {
    const name = ref.slice(11)
    local.set(name, oid)
    if (up) upstream.set(name, up)
  } else tracking.set(ref, oid)
}

const remote = new Map()
let remoteHead = null
let remoteVerified = false
if (target) {
  const result = git(['ls-remote', '--symref', '--', target, 'HEAD', 'refs/heads/*'], root, true)
  remoteVerified = result !== null
  for (const line of lines(result ?? '')) {
    const [value, ref] = line.split('\t')
    if (ref === 'HEAD' && value.startsWith('ref: refs/heads/')) remoteHead = value.slice(16)
    if (ref.startsWith('refs/heads/')) remote.set(ref.slice(11), value)
  }
}
const baseName = options.base ?? remoteHead
const baseOid = (remotes.length ? remote : local).get(baseName)
const base = baseOid ? (target ? target + '/' : '') + baseName : null
const shallow = git(['rev-parse', '--is-shallow-repository']) === 'true'
const current = git(['symbolic-ref', '--quiet', 'HEAD'], root, true)?.slice(11) ?? null
const selected = name => !options.quick || (name && (name === current || name === options.source))
const cache = new Map()

function relation(oid) {
  if (cache.has(oid)) return cache.get(oid)
  const result = { oid, state: 'unknown' }
  cache.set(oid, result)
  if (!baseOid || !oid) return result
  if (oid === baseOid) return Object.assign(result, { state: 'same-head', ahead: 0, behind: 0 })
  if (shallow) return result
  const counts = git(['rev-list', '--left-right', '--count', baseOid + '...' + oid], root, true)
  if (!counts) return result
  const [behind, ahead] = counts.split(/\s+/).map(Number)
  const sameTree = ahead && git(['rev-parse', oid + '^{tree}']) === git(['rev-parse', baseOid + '^{tree}'])
  result.ahead = ahead
  result.behind = behind
  result.state = ahead === 0 ? 'merged' : sameTree ? 'same-tree' : 'review'
  if (ahead && local.has(baseName)) {
    const pending = git(['rev-list', '--count', local.get(baseName) + '..' + oid], root, true)
    result.inLocalBase = pending === null ? null : pending === '0'
  }
  return result
}

function localInfo(name, oid) {
  const up = upstream.get(name)
  const prefix = 'refs/remotes/' + target + '/'
  const remoteName = up?.startsWith(prefix) ? up.slice(prefix.length) : name
  const published = remote.get(remoteName)
  const info = { ...relation(oid), upstream: up, remoteName }
  if (remoteVerified) {
    info.pushed = published && published !== oid ? null : published === oid
    if (published && published !== oid && !shallow) {
      const counts = git(['rev-list', '--left-right', '--count', oid + '...' + published], root, true)
      if (counts) {
        const [ahead, behind] = counts.split(/\s+/).map(Number)
        info.sync = { ahead, behind }
        info.pushed = ahead === 0
      }
    }
  }
  return info
}

function inspectTree(block) {
  const fields = Object.fromEntries(block.split('\0').map(line => {
    const i = line.indexOf(' ')
    return i < 0 ? [line, true] : [line.slice(0, i), line.slice(i + 1)]
  }))
  const dir = fields.worktree
  const branch = fields.branch?.slice(11)
  const detached = Boolean(fields.detached)
  const tree = { path: dir, branch, detached, oid: fields.HEAD, locked: !!fields.locked, prunable: !!fields.prunable }
  if (options.quick && !selected(branch) && dir !== root && !(detached && existsSync(dir) && realpathSync(dir) === root)) return null
  if (fields.bare || fields.prunable || !existsSync(dir)) return { ...tree, unavailable: true }
  if (detached) tree.relation = relation(fields.HEAD)
  const status = git(['status', '--porcelain=v1', '-z', '--untracked-files=all', '--ignore-submodules=none'], dir, true)
  if (status === null) return { ...tree, unavailable: true }
  const changes = { staged: 0, modified: 0, untracked: 0 }
  const records = status.split('\0')
  for (let i = 0; i < records.length - 1; i++) {
    const [x, y] = records[i]
    if (x === '?') changes.untracked++
    else {
      if (x !== ' ') changes.staged++
      if (y !== ' ') changes.modified++
      if (x === 'R' || x === 'C') i++
    }
  }
  const operations = ['MERGE_HEAD', 'CHERRY_PICK_HEAD', 'REVERT_HEAD', 'rebase-merge', 'rebase-apply', 'sequencer', 'BISECT_START']
  const paths = git(['rev-parse', '--path-format=absolute', ...operations.flatMap(name => ['--git-path', name])], dir).split('\n')
  return { ...tree, changes, operations: operations.filter((_, i) => existsSync(paths[i])) }
}

const worktrees = git(['worktree', 'list', '--porcelain', '-z']).split('\0\0').filter(Boolean).map(inspectTree).filter(Boolean)
const branches = Object.fromEntries([...local].filter(([name]) => selected(name)).map(([name, oid]) => [name, localInfo(name, oid)]))
const relevant = new Set(Object.values(branches).map(info => info.remoteName))
const remoteBranches = Object.fromEntries([...remote].filter(([name]) => selected(name) || relevant.has(name)).map(([name, oid]) => [name, relation(oid)]))
const stale = []
if (remoteVerified && !options.quick) {
  for (const ref of tracking.keys()) {
    const prefix = 'refs/remotes/' + target + '/'
    if (ref.startsWith(prefix) && !ref.endsWith('/HEAD') && !remote.has(ref.slice(prefix.length))) stale.push(ref)
  }
}
console.log(JSON.stringify({
  root, current, remotes, target, remoteHead, remoteVerified, base, baseOid, shallow,
  local: branches, remote: remoteBranches, stale, worktrees,
  stashes: options.quick ? undefined : lines(git(['stash', 'list', '--format=%gd %H %cs'])),
}, null, 2))
