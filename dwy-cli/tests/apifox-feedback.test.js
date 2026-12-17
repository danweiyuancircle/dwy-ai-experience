import test from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { mkdtempSync, mkdirSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'

const script = fileURLToPath(new URL('../templates/ai-tools/skills/通用/dwy-apifox-feedback/scripts/targets.mjs', import.meta.url))

test('反馈目录按工作区隔离，允许多项目和同项目多目录，解绑不影响其他绑定', t => {
  const home = mkdtempSync(join(tmpdir(), 'apifox-feedback-'))
  t.after(() => rmSync(home, { recursive: true, force: true }))
  const other = join(home, 'other')
  mkdirSync(other)
  const run = (cwd, ...args) => JSON.parse(execFileSync(process.execPath, [script, ...args], {
    cwd, env: { ...process.env, HOME: home, USERPROFILE: home }, stdio: 'pipe',
  })).targets
  assert.deepEqual(run(home, 'list'), [])
  run(home, 'bind', '1', '2', 'A', '问题反馈')
  run(home, 'bind', '1', '3', 'A', 'SDK/反馈')
  run(home, 'bind', '4', '5', 'B', '问题反馈')
  assert.equal(run(home, 'bind', '1', '2', 'A', '问题反馈').length, 3)
  assert.deepEqual(run(other, 'list'), [])
  assert.throws(() => run(home, 'unbind', '../1', '2'))
  run(home, 'unbind', '1', '2')
  assert.deepEqual(run(home, 'list').map(x => x.folderId).sort(), ['3', '5'])
})
