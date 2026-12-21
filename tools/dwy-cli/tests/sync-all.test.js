import test from 'node:test'
import assert from 'node:assert/strict'
import fs from 'fs-extra'
import os from 'node:os'
import path from 'node:path'
import {
  ACTION_SYNC,
  buildPlatformDefaultsFromLocalState,
  buildSelectionDefaultsFromSyncState,
  runDwy,
  syncAll,
} from '../src/sync-all.js'

function buildSelected() {
  return {
    skills: [
      { name: 'dwy-shared' },
    ],
    rules: [
      { name: 'dwy-vue.md' },
    ],
    commands: [
      { name: 'release.md' },
    ],
    hooks: [
      { name: 'pre-check.sh' },
    ],
  }
}

test('buildSelectionDefaultsFromSyncState prefers stored sync state selections', () => {
  const existing = {
    skills: new Set(['existing-skill']),
    rules: new Set(['existing-rule.md']),
    commands: new Set(['existing-command.md']),
    hooks: new Set(['existing-hook.sh']),
  }

  const syncState = {
    version: 1,
    platforms: {
      claude: {
        skills: ['state-skill'],
        rules: ['state-rule.md'],
        commands: ['state-command.md'],
        hooks: ['state-hook.sh'],
      },
      codex: {
        skills: ['state-skill', 'codex-skill'],
        rules: ['codex-rule.md'],
        hooks: ['codex-hook.sh'],
      },
      cursor: {
        rules: ['cursor-rule.md'],
      },
      opencode: {
        skills: ['opencode-skill'],
        commands: ['opencode-command.md'],
      },
    },
  }

  const defaults = buildSelectionDefaultsFromSyncState(existing, syncState)

  assert.deepEqual([...defaults.skills].sort(), ['codex-skill', 'opencode-skill', 'state-skill'])
  assert.deepEqual([...defaults.rules].sort(), ['codex-rule.md', 'cursor-rule.md', 'state-rule.md'])
  assert.deepEqual([...defaults.commands].sort(), ['opencode-command.md', 'state-command.md'])
  assert.deepEqual([...defaults.hooks].sort(), ['codex-hook.sh', 'state-hook.sh'])
})

test('buildSelectionDefaultsFromSyncState falls back to existing scan when sync state is empty', () => {
  const existing = {
    skills: new Set(['existing-skill']),
    rules: new Set(['existing-rule.md']),
    commands: new Set(['existing-command.md']),
    hooks: new Set(['existing-hook.sh']),
  }

  const defaults = buildSelectionDefaultsFromSyncState(existing, {
    version: 1,
    platforms: {},
  })

  assert.deepEqual([...defaults.skills], ['existing-skill'])
  assert.deepEqual([...defaults.rules], ['existing-rule.md'])
  assert.deepEqual([...defaults.commands], ['existing-command.md'])
  assert.deepEqual([...defaults.hooks], ['existing-hook.sh'])
})

test('平台默认只选 Codex，空配置目录不能视为已同步', async t => {
  const tempDir = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-platform-defaults-'))
  t.after(() => fs.remove(tempDir))

  await fs.ensureDir(path.join(tempDir, '.claude'))
  await fs.ensureDir(path.join(tempDir, '.codex'))
  await fs.ensureDir(path.join(tempDir, '.agents'))
  await fs.ensureDir(path.join(tempDir, '.cursor', 'rules'))
  await fs.ensureDir(path.join(tempDir, '.opencode'))

  const defaults = await buildPlatformDefaultsFromLocalState(tempDir)

  assert.deepEqual(defaults, ['codex'])
})

test('首次同步默认只选 Codex', async t => {
  const tempDir = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-platform-defaults-empty-'))
  t.after(() => fs.remove(tempDir))

  const defaults = await buildPlatformDefaultsFromLocalState(tempDir)

  assert.deepEqual(defaults, ['codex'])
})

test('平台默认恢复当前范围已同步 CLI，保留配置缺失的修复入口', async t => {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-platform-history-'))
  t.after(() => fs.remove(root))
  const projectDir = path.join(root, 'project'), homeDir = path.join(root, 'home')
  await fs.outputJson(path.join(projectDir, '.dwy/sync-state.json'), {
    platforms: { claude: { skills: ['dwy-shared'] }, cursor: { rules: ['vue.md'] } },
  })
  await fs.outputJson(path.join(homeDir, '.dwy/sync-state.json'), {
    platforms: { opencode: { skills: ['dwy-shared'] } },
  })
  assert.deepEqual((await buildPlatformDefaultsFromLocalState(projectDir)).sort(), ['claude', 'codex', 'cursor'])
  assert.deepEqual((await buildPlatformDefaultsFromLocalState(homeDir, 'global')).sort(), ['codex', 'opencode'])
})

test('旧同步缺少状态记录时仍通过有效托管入口恢复 CLI', async t => {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-platform-entries-'))
  t.after(() => fs.remove(root))
  await fs.outputFile(path.join(root, '.claude/skills/dwy-shared/SKILL.md'), '# Shared')
  await fs.outputFile(path.join(root, '.opencode/skills/personal/SKILL.md'), '# Personal')
  await fs.outputFile(path.join(root, '.cursor/rules/dwy-vue.mdc'), '# Managed rule')
  assert.deepEqual((await buildPlatformDefaultsFromLocalState(root)).sort(), ['claude', 'codex', 'cursor'])
})

test('syncAll mirrors one selected configuration to Claude Code and Codex', async t => {
  const tempDir = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-sync-all-'))
  t.after(() => fs.remove(tempDir))
  const sourceDir = path.join(tempDir, 'templates', 'ai-tools')
  const projectDir = path.join(tempDir, 'project')

  await fs.outputFile(
    path.join(sourceDir, 'skills', '基础', 'dwy-shared', 'SKILL.md'),
    '---\ndescription: Shared skill\n---\n# Shared skill\n',
  )
  await fs.outputFile(
    path.join(sourceDir, 'rules', 'Vue', 'dwy-vue.md'),
    '---\ndescription: Vue rule\npaths:\n  - "foundations/web/**/*.vue"\n---\n# Vue rule\nUse Vue carefully.\n',
  )
  await fs.outputFile(path.join(sourceDir, 'commands', 'release.md'), '# Release\n')
  await fs.outputFile(path.join(sourceDir, 'hooks', 'Git', 'pre-check.sh'), '#!/bin/sh\necho claude\n')
  await fs.outputJson(path.join(sourceDir, 'hook-manifests', 'hooks.json'), [
    {
      name: 'pre-check.sh',
      event: 'PreToolUse',
      matcher: 'Bash',
      platforms: ['claude', 'codex'],
      timeout: 30,
    },
  ])

  await fs.ensureDir(path.join(projectDir, '.claude', 'skills', 'dwy-shared'))
  await fs.outputFile(path.join(projectDir, '.claude', 'rules', 'dwy-vue.md'), 'old')
  await fs.outputFile(path.join(projectDir, '.claude', 'commands', 'release.md'), 'old')
  await fs.outputFile(path.join(projectDir, '.claude', 'hooks', 'pre-check.sh'), 'old')

  await syncAll({
    sourceDir,
    homeDir: path.join(tempDir, 'home'),
    projectDir,
    selected: buildSelected(),
    selectedPlatforms: ['claude', 'codex'],
  })

  assert.equal(
    await fs.readFile(path.join(projectDir, '.claude', 'skills', 'dwy-shared', 'SKILL.md'), 'utf-8'),
    '---\ndescription: Shared skill\n---\n# Shared skill\n',
  )
  assert.equal(
    await fs.readFile(path.join(projectDir, '.claude', 'commands', 'release.md'), 'utf-8'),
    'old',
  )
  assert.equal(
    await fs.readFile(path.join(projectDir, '.agents', 'skills', 'dwy-shared', 'SKILL.md'), 'utf-8'),
    '---\ndescription: Shared skill\n---\n# Shared skill\n',
  )
  assert.equal(
    await fs.readFile(path.join(projectDir, '.codex', 'hooks', 'pre-check.sh'), 'utf-8'),
    '#!/bin/sh\necho claude\n',
  )

  const agentsMd = await fs.readFile(path.join(projectDir, 'AGENTS.md'), 'utf-8')
  assert.match(agentsMd, /<!-- DWY-RULES:START/)
  assert.match(agentsMd, /Use Vue carefully\./)
})

test('syncAll keeps stale managed items until deletion is confirmed', async t => {
  const tempDir = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-sync-all-stale-'))
  t.after(() => fs.remove(tempDir))
  const sourceDir = path.join(tempDir, 'templates', 'ai-tools')
  const projectDir = path.join(tempDir, 'project')

  await fs.outputFile(
    path.join(sourceDir, 'skills', '基础', 'dwy-shared', 'SKILL.md'),
    '---\ndescription: Shared skill\n---\n# Shared skill\n',
  )
  await fs.outputFile(
    path.join(sourceDir, 'rules', 'Vue', 'dwy-vue.md'),
    '---\ndescription: Vue rule\n---\n# Vue rule\nUse Vue carefully.\n',
  )
  await fs.outputFile(path.join(sourceDir, 'commands', 'release.md'), '# Release\n')
  await fs.outputJson(path.join(sourceDir, 'hook-manifests', 'hooks.json'), [])

  const selected = {
    skills: [{ name: 'dwy-shared' }],
    rules: [{ name: 'dwy-vue.md' }],
    commands: [{ name: 'release.md' }],
    hooks: [],
  }

  await syncAll({
    sourceDir,
    homeDir: path.join(tempDir, 'home'),
    projectDir,
    selected,
    selectedPlatforms: ['claude', 'codex', 'opencode'],
  })

  await fs.remove(path.join(sourceDir, 'skills', '基础', 'dwy-shared'))
  await fs.remove(path.join(sourceDir, 'rules', 'Vue', 'dwy-vue.md'))

  await syncAll({
    sourceDir,
    homeDir: path.join(tempDir, 'home'),
    projectDir,
    selected: {
      skills: [],
      rules: [],
      commands: [{ name: 'release.md' }],
      hooks: [],
    },
    selectedPlatforms: ['claude', 'codex', 'opencode'],
    staleRemovals: {
      claude: { skills: [], rules: [] },
      codex: { skills: [], rules: [] },
      opencode: { rules: [] },
    },
  })

  assert.equal(await fs.pathExists(path.join(projectDir, '.claude', 'skills', 'dwy-shared', 'SKILL.md')), true)
  assert.equal(await fs.pathExists(path.join(projectDir, '.claude', 'rules', 'dwy-vue.md')), false)
  assert.equal(await fs.pathExists(path.join(projectDir, '.agents', 'skills', 'dwy-shared', 'SKILL.md')), true)

  const preservedAgentsMd = await fs.readFile(path.join(projectDir, 'AGENTS.md'), 'utf-8')
  assert.match(preservedAgentsMd, /dwy-vue\.md/)

  await syncAll({
    sourceDir,
    homeDir: path.join(tempDir, 'home'),
    projectDir,
    selected: {
      skills: [],
      rules: [],
      commands: [{ name: 'release.md' }],
      hooks: [],
    },
    selectedPlatforms: ['claude', 'codex', 'opencode'],
    staleRemovals: {
      claude: { skills: ['dwy-shared'], rules: ['dwy-vue.md'] },
      codex: { skills: ['dwy-shared'], rules: ['dwy-vue.md'] },
      opencode: { rules: ['dwy-vue.md'] },
    },
  })

  assert.equal(await fs.pathExists(path.join(projectDir, '.claude', 'skills', 'dwy-shared', 'SKILL.md')), false)
  assert.equal(await fs.pathExists(path.join(projectDir, '.claude', 'rules', 'dwy-vue.md')), false)
  assert.equal(await fs.pathExists(path.join(projectDir, '.agents', 'skills', 'dwy-shared', 'SKILL.md')), false)

  const finalAgentsMd = await fs.readFile(path.join(projectDir, 'AGENTS.md'), 'utf-8')
  assert.doesNotMatch(finalAgentsMd, /dwy-vue\.md/)
})

test('syncAll migrates old packs state and keeps only explicit item selections', async t => {
  const tempDir = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-sync-packs-state-'))
  t.after(() => fs.remove(tempDir))
  const sourceDir = path.join(tempDir, 'templates', 'ai-tools')
  const projectDir = path.join(tempDir, 'project')

  await fs.outputFile(
    path.join(sourceDir, 'skills', '基础', 'dwy-shared', 'SKILL.md'),
    '---\ndescription: Shared skill\n---\n# Shared skill\n',
  )
  await fs.outputJson(path.join(sourceDir, 'hook-manifests', 'hooks.json'), [])
  await fs.ensureDir(path.join(projectDir, '.claude'))

  await fs.outputJson(path.join(projectDir, '.dwy', 'sync-state.json'), {
    version: 1,
    platforms: { claude: { skills: ['dwy-shared'], rules: [], commands: [], hooks: [] } },
    selectionStyle: 'packs',
    packs: { stacks: ['common', 'vue'], scenes: ['media'] },
  })

  await syncAll({
    sourceDir,
    homeDir: path.join(tempDir, 'home'),
    projectDir,
    selected: { skills: [{ name: 'dwy-shared' }], rules: [], commands: [], hooks: [] },
    selectedPlatforms: ['claude'],
    staleRemovals: { claude: { skills: [], rules: [], commands: [], hooks: [] } },
    skillScope: { destinations: ['project'], globalSkills: [] },
    syncMode: 'all',
  })

  const state = await fs.readJson(path.join(projectDir, '.dwy', 'sync-state.json'))
  assert.deepEqual(state.platforms.claude.skills, ['dwy-shared'])
  assert.equal(await fs.pathExists(path.join(projectDir, '.claude', 'skills', 'dwy-shared', 'SKILL.md')), true)
  assert.equal('packs' in state, false)
  assert.equal('selectionStyle' in state, false)
})

test('runDwy action=sync 走项目同步，不进刷新分支', async t => {
  const tempDir = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-run-dwy-sync-'))
  t.after(() => fs.remove(tempDir))
  const sourceDir = path.join(tempDir, 'templates', 'ai-tools')
  const projectDir = path.join(tempDir, 'project')

  await fs.outputFile(
    path.join(sourceDir, 'skills', '基础', 'dwy-shared', 'SKILL.md'),
    '---\ndescription: Shared skill\n---\n# Shared skill\n',
  )
  await fs.outputJson(path.join(sourceDir, 'hook-manifests', 'hooks.json'), [])
  await fs.ensureDir(path.join(projectDir, '.claude'))

  await runDwy({
    action: ACTION_SYNC,
    sourceDir,
    homeDir: path.join(tempDir, 'home'),
    projectDir,
    selected: buildSelected(),
    selectedPlatforms: ['claude'],
    staleRemovals: { claude: { skills: [], rules: [], commands: [], hooks: [] } },
    skillScope: { destinations: ['project'], globalSkills: [] },
    syncMode: 'all',
  })

  assert.equal(
    await fs.pathExists(path.join(projectDir, '.claude', 'skills', 'dwy-shared', 'SKILL.md')),
    true,
  )
})
