import assert from 'node:assert/strict'
import { execFileSync, spawnSync } from 'node:child_process'
import { copyFileSync, chmodSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import path from 'node:path'
import { test } from 'node:test'
import { fileURLToPath } from 'node:url'

const hook = fileURLToPath(new URL('../templates/ai-tools/hooks/Git/pre-git-commit-check.sh', import.meta.url))

test('Changelog 只检查暂存的变更条目，原生提交和 AI 命令均拦截', t => {
  const cwd = mkdtempSync(path.join(tmpdir(), 'dwy-changelog-'))
  t.after(() => rmSync(cwd, { recursive: true, force: true }))
  const git = (...args) => execFileSync('git', args, { cwd, encoding: 'utf8' }).trim()
  git('init', '-q')
  git('config', 'core.hooksPath', '.git/hooks')
  git('config', 'user.name', 'Test')
  git('config', 'user.email', 'test@example.org')
  git('config', 'commit.gpgsign', 'false')
  const file = path.join(cwd, 'CHANGELOG.md')
  const stage = text => {
    writeFileSync(file, text)
    git('add', 'CHANGELOG.md')
  }
  const legacy = '## 0.1.0\n- 原记录\n'
  stage(legacy)
  git('commit', '-qm', 'initial')
  const native = path.join(cwd, '.git/hooks/pre-commit')
  copyFileSync(hook, native)
  chmodSync(native, 0o755)
  const check = command => spawnSync('bash', [hook], {
    encoding: 'utf8', input: JSON.stringify({ cwd, tool_input: { cmd: command } }),
  })
  stage('# Changelog\n### [Unreleased]\n')
  assert.equal(check('git commit -m test').status, 2)
  for (const title of ['未发布', '[Unreleased]', '1.0.0', '2026-01-01', '1.0.0 - 2026-02-30']) {
    stage('## ' + title + '\n' + legacy)
    const result = check('git commit -m test')
    assert.equal(result.status, 2, result.stderr)
  }
  stage(legacy + '- 新内容\n')
  writeFileSync(file, legacy)
  const tree = git('write-tree')
  const result = spawnSync('git', ['commit', '-m', 'invalid'], { cwd, encoding: 'utf8' })
  assert.notEqual(result.status, 0)
  assert.match(result.stderr, /CHANGELOG.md:1/)
  assert.equal(git('write-tree'), tree)
  assert.equal(check('git status').status, 0)
  stage('# Changelog\n## [1.0.0-rc.1] - 2026-01-01\n### Added\n- 功能\n' + legacy)
  writeFileSync(file, '## 未发布\n')
  assert.equal(check('git commit -m release').status, 0)
  git('commit', '-qm', 'release')
  writeFileSync(path.join(cwd, 'ordinary'), 'ok')
  git('add', 'ordinary')
  git('commit', '-qm', 'ordinary')
  writeFileSync(path.join(cwd, 'ordinary'), '// TESTCODE: fixture\n')
  git('add', 'ordinary')
  const blocked = spawnSync('git', ['commit', '-m', 'marker'], { cwd, encoding: 'utf8' })
  assert.match(blocked.stderr, /testcodeConfirmed/)
  stage('## 未发布\n')
  const approved = 'dwy.testcodeConfirmed=' + git('write-tree')
  const invalid = spawnSync('git', ['-c', approved, 'commit', '-m', 'invalid'], { cwd, encoding: 'utf8' })
  assert.match(invalid.stderr, /CHANGELOG.md:1/)
  stage(git('show', 'HEAD:CHANGELOG.md') + '\n')
  git('-c', 'dwy.testcodeConfirmed=' + git('write-tree'), 'commit', '-qm', 'confirmed')
})

test('Changelog 纯目录重命名且内容不变时放行', t => {
  const cwd = mkdtempSync(path.join(tmpdir(), 'dwy-changelog-rename-'))
  t.after(() => rmSync(cwd, { recursive: true, force: true }))
  const git = (...args) => execFileSync('git', args, { cwd, encoding: 'utf8' }).trim()
  git('init', '-q')
  git('config', 'user.name', 'Test')
  git('config', 'user.email', 'test@example.org')
  git('config', 'commit.gpgsign', 'false')
  const oldFile = path.join(cwd, 'old', 'CHANGELOG.md')
  const newDir = path.join(cwd, 'renamed')
  execFileSync('mkdir', ['-p', path.dirname(oldFile), newDir])
  writeFileSync(oldFile, '## 0.1.0\n- 历史记录\n')
  git('add', 'old/CHANGELOG.md')
  git('commit', '-qm', 'initial')
  git('mv', 'old/CHANGELOG.md', 'renamed/CHANGELOG.md')
  const result = spawnSync('bash', [hook], {
    encoding: 'utf8', input: JSON.stringify({ cwd, tool_input: { cmd: 'git commit -m rename' } }),
  })
  assert.equal(result.status, 0, result.stderr)
})
