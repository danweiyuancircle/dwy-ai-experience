// 从业务仓库根目录运行。每个绑定独立保存，切换项目不会覆盖其他目录。
import { createHash, randomUUID } from 'node:crypto'
import { mkdirSync, readFileSync, readdirSync, realpathSync, renameSync, rmSync, writeFileSync } from 'node:fs'
import { homedir } from 'node:os'
import { join } from 'node:path'

const workspace = realpathSync('.')
const key = createHash('sha256').update(workspace).digest('hex')
const dir = join(homedir(), '.dwy', 'apifox-feedback', key)
const [action, ...args] = process.argv.slice(2)

function check({ projectId, folderId, project, folder, branch }) {
  if (![projectId, folderId].every(id => typeof id === 'string' && /^[1-9]\d*$/.test(id))
    || ![project, folder].every(name => typeof name === 'string' && name.trim())
    || branch !== 'main') throw new Error('绑定无效，核实项目和目录后重新绑定')
}

mkdirSync(dir, { recursive: true, mode: 0o700 })
const file = (projectId, folderId) => join(dir, projectId + '-' + folderId + '.json')
if (action === 'bind' && args.length === 4) {
  const [projectId, folderId, project, folder] = args
  const target = { projectId, folderId, project, folder, branch: 'main' }
  check(target)
  const temp = join(dir, randomUUID())
  writeFileSync(temp, JSON.stringify(target), { mode: 0o600, flag: 'wx' })
  renameSync(temp, file(projectId, folderId))
} else if (action === 'unbind' && args.length === 2 && args.every(id => /^[1-9]\d*$/.test(id))) {
  rmSync(file(...args))
} else if (action !== 'list' || args.length) {
  throw new Error('用法：list | bind projectId folderId project folder | unbind projectId folderId')
}

const targets = readdirSync(dir).filter(name => name.endsWith('.json')).map(name => {
  const target = JSON.parse(readFileSync(join(dir, name), 'utf8'))
  check(target)
  if (file(target.projectId, target.folderId) !== join(dir, name)) throw new Error('绑定编号与文件不符')
  return target
})
console.log(JSON.stringify({ workspace, targets }))
