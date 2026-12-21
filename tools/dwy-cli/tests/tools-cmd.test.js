import assert from 'node:assert/strict'
import { execFileSync, spawnSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'
import test from 'node:test'
import { runToolsCommand } from '../src/tools-cmd.js'

const cli = fileURLToPath(new URL('../bin/index.js', import.meta.url))
const catalog = fileURLToPath(new URL('../../../third-party-tools.json', import.meta.url))

test('真实 CLI 读取仓库清单，展示三类条目且非交互安装失败', () => {
  const output = execFileSync(process.execPath, [cli, 'tools', '--file', catalog], { encoding: 'utf8' })
  for (const id of ['karpathy-guidelines', 'openai-developer-docs', 'github-cli']) {
    assert.ok(output.includes(id))
  }
  const result = spawnSync(process.execPath, [cli, 'tools', '--file', catalog, 'install', 'github-cli'], {
    encoding: 'utf8',
    timeout: 5000,
  })
  assert.equal(result.status, 1)
  assert.match(result.stderr, /交互终端/)
})

test('每次重新读取远端，确认前只展示，确认后才执行所选项的固定命令', async () => {
  const skill = { id: 'sample', kind: 'skill', source: 'owner/repo', skill: 'sample', url: 'https://github.com/owner/repo' }
  const mcp = { id: 'docs', kind: 'codex-mcp', source: 'https://example.com/mcp', url: 'https://example.com/docs' }
  const tool = { id: 'git', kind: 'brew', source: 'git', url: 'https://git-scm.com/' }
  const calls = []
  let reads = 0
  let confirmed = false
  const deps = {
    fetchFn: async (url, options) => {
      assert.match(url, /\/develop\/third-party-tools\.json$/)
      assert.equal(options.cache, 'no-store')
      reads += 1
      return { ok: true, json: async () => ({ version: 1, entries: reads === 1 ? [skill] : [skill, mcp, tool] }) }
    },
    runCommand: async (cmd, args) => { calls.push([cmd, args]) },
    confirmFn: async () => confirmed,
  }
  assert.deepEqual((await runToolsCommand([], deps)).map(entry => entry.id), ['sample'])
  assert.equal((await runToolsCommand(['install', 'docs', 'sample'], deps)).cancelled, true)
  assert.deepEqual(calls, [])
  confirmed = true
  await runToolsCommand(['install', 'docs', 'sample', 'git'], deps)
  assert.equal(reads, 3)
  assert.deepEqual(calls, [
    ['codex', ['mcp', 'add', 'docs', '--url', 'https://example.com/mcp']],
    ['npx', ['skills', 'add', 'owner/repo', '-g', '-a', 'codex', '-s', 'sample', '-y']],
    ['brew', ['install', 'git']],
  ])
})

test('未知条目、无效远端来源与 HTTP 失败均在执行前报错', async () => {
  const entry = { id: 'sample', kind: 'brew', source: 'git', url: 'https://git-scm.com/' }
  const read = entries => async () => ({ ok: true, json: async () => ({ version: 1, entries }) })
  const runCommand = () => assert.fail('不应执行任何安装')
  const confirmFn = () => assert.fail('不应询问确认')
  const deps = { runCommand, confirmFn }
  const install = ['install', 'sample', 'missing']
  await assert.rejects(runToolsCommand(install, { ...deps, fetchFn: read([entry]) }), /missing/)
  await assert.rejects(runToolsCommand(install, { ...deps, fetchFn: read([entry, entry]) }), /重复/)
  await assert.rejects(runToolsCommand(install, { ...deps, fetchFn: read([{ ...entry, source: '--help' }]) }), /source/)
  for (const source of ['https://example.com/mcp&other', 'https://example.com/%VALUE%', 'https://example.com/mcp;other']) {
    const mcp = { ...entry, kind: 'codex-mcp', source }
    await assert.rejects(runToolsCommand(['install', 'sample'], { ...deps, fetchFn: read([mcp]) }), /source/)
  }
  await assert.rejects(runToolsCommand([], { fetchFn: async () => ({ ok: false, status: 404 }) }), /404/)
  const guide = { id: 'help', kind: 'guide', url: 'https://example.com/guide' }
  let catalogRead = false
  await runToolsCommand(['install', 'help'], {
    ...deps,
    fetchFn: async () => {
      catalogRead = true
      return read([guide])()
    },
  })
  assert.ok(catalogRead)
})
