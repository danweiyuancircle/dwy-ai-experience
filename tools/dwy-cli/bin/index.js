#!/usr/bin/env node

import { parseArgs } from 'node:util'
import { readFileSync } from 'fs'
import { fileURLToPath } from 'url'
import { dirname, resolve } from 'path'
import { runDwy, migrateSkills, refreshAll } from '../src/sync-all.js'
import { selfUpgrade } from '../src/self-upgrade.js'
import { buildHelpText, buildZshCompletion } from '../src/cli-help.js'
import { manageTemplateSource } from '../src/template-source.js'
import { runSkillsCommand } from '../src/skills-cmd.js'
import { runToolsCommand } from '../src/tools-cmd.js'

const __dirname = dirname(fileURLToPath(import.meta.url))
const pkg = JSON.parse(readFileSync(resolve(__dirname, '..', 'package.json'), 'utf-8'))
const argv = process.argv.slice(2)

/** 是否请求帮助（含 -h / --help / help） */
function wantsHelp(args) {
  return args.includes('--help') || args.includes('-h') || args[0] === 'help'
}

function printHelp() {
  console.log(buildHelpText(pkg.version))
}

if ((argv.includes('--version') || argv.includes('-V')) && argv[0] !== 'skills') {
  console.log(pkg.version)
} else if (argv[0] === 'skills') {
  try {
    await runSkillsCommand(argv.slice(1))
  } catch (error) {
    console.error(error.message)
    process.exitCode = 1
  }
} else if (argv[0] === 'tools') {
  try {
    const result = await runToolsCommand(argv.slice(1))
    if (result?.failed?.length) process.exitCode = 1
  } catch (error) {
    console.error(error.message)
    process.exitCode = 1
  }
} else if (argv[0] === 'refresh' && !wantsHelp(argv)) {
  try {
    const { values } = parseArgs({ args: argv.slice(1), options: {
      current: { type: 'boolean' }, 'dry-run': { type: 'boolean' }, workspace: { type: 'string', multiple: true, default: [] },
    } })
    if (values.current && values.workspace.length) throw new Error('--current 不能与 --workspace 同用')
    if (values.workspace.some(dir => !dir.trim())) throw new Error('--workspace 需要工作区路径')
    await refreshAll({ current: values.current, dryRun: values['dry-run'], workspaceRoots: values.workspace.map(dir => resolve(dir)) })
  } catch (error) {
    console.error(error.message)
    process.exitCode = 1
  }
} else if (['upgrade', 'migrate', 'source'].includes(argv[0])) {
  if (argv.length > (argv[0] === 'source' ? 2 : 1)) {
    console.error(`未知命令: dwy ${argv.join(' ')}`)
    printHelp()
    process.exitCode = 1
  } else {
    try {
      if (argv[0] === 'upgrade') await selfUpgrade()
      if (argv[0] === 'migrate') await migrateSkills()
      if (argv[0] === 'source') await manageTemplateSource(argv[1])
    } catch (error) {
      console.error(error.message)
      process.exitCode = 1
    }
  }
} else if (wantsHelp(argv)) {
  printHelp()
} else if (argv[0] === 'completion') {
  if (argv.length === 2 && argv[1] === 'zsh') {
    console.log(buildZshCompletion())
  } else {
    console.error('用法：dwy completion zsh')
    process.exitCode = 1
  }
} else if (argv.length === 0 || (argv[0] === 'sync' && (argv.length === 1 || (argv.length === 2 && argv[1] === '--show-hidden')))) {
  await runDwy({ showHidden: argv[1] === '--show-hidden' })
} else {
  console.error(`未知命令: ${argv.join(' ')}`)
  printHelp()
  process.exitCode = 1
}
