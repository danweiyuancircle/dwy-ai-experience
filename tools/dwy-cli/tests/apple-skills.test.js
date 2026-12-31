import { test } from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs/promises'
import path from 'node:path'
import os from 'node:os'
import { scanRules, scanSkills } from '../src/sync.js'
import { copySkillsToProjectPlatforms } from '../src/sync-global-skills.js'

const source = path.resolve('templates/ai-tools')
const names = ['dwy-apple-appkit', 'dwy-swift', 'dwy-apple-architecture', 'dwy-ios', 'dwy-macos', 'dwy-debug-build-run']

test('Apple 平台与 Swift 指向统一的 UI 决策和 AppKit 组件资料', async () => {
  const apple = path.join(source, 'skills/Apple')
  const design = await fs.readFile(path.join(source, 'skills/通用/dwy-ui/SKILL.md'), 'utf8')
  assert.match(design, /新项目.*AppleAppKit.*基础库主题/)
  const kit = await fs.readFile(path.join(apple, 'dwy-apple-appkit/SKILL.md'), 'utf8')
  assert.match(kit, /已有.*基础组件.*必须使用/)
  assert.doesNotMatch(kit, /优先复用控件与容器/)
  for (const name of ['dwy-ios', 'dwy-macos', 'dwy-swift']) {
    const entry = await fs.readFile(path.join(apple, name, 'SKILL.md'), 'utf8')
    assert.match(entry, /\bdwy-ui\b/, name)
    assert.match(entry, /\bdwy-apple-appkit\b/, name)
    const guide = name === 'dwy-swift' ? 'conventions.md' : 'design-system.md'
    const reference = await fs.readFile(path.join(apple, name, 'references', guide), 'utf8')
    // 平台指南可标明能力的起始版本，依赖版本仍由 AppKit 指南统一维护。
    const guideText = entry + reference
    for (const [, version] of guideText.matchAll(/AppleAppKit (\d+\.\d+\.\d+(?: 起，)?)/g)) {
      assert.ok(version.endsWith(' 起，') && kit.includes(version), name)
    }
    assert.doesNotMatch(guideText, /\b(?:EDropdown|ESettingsRow|EControlTheme|ESheet|ETabs)\b/, name)
  }
  const ui = await fs.readFile(path.join(apple, 'dwy-apple-appkit/references/ui.md'), 'utf8')
  for (const example of ['ManagementPageExample', 'SwipeActionExample', 'SettingsGroupExample']) {
    assert.ok(ui.includes(example), example)
  }
})

test('双端六类布局都能定位到对应平台的 Playground 源码', async () => {
  const guide = await fs.readFile(path.join(source, 'skills/Apple/dwy-apple-appkit/references/ui.md'), 'utf8')
  for (const task of ['设置', '管理列表', '详情', '编辑', '网格', '任务弹层']) {
    const row = guide.split('\n').find(line => line.startsWith(`| ${task} |`))
    assert.ok(row, task)
    const [, , , mac, ios] = row.split('|')
    if (task === '设置') {
      assert.match(mac, /模态.*左侧.*右侧/)
      assert.match(ios, /单页分组/)
      assert.doesNotMatch(mac, /单列|内嵌/)
      assert.doesNotMatch(ios, /再导航|分段切换/)
    }
    for (const [platform, cell] of [['macOS', mac], ['iOS', ios]]) {
      const files = [...cell.matchAll(/`([\w/]+\.swift)`/g)]
      assert.ok(files.length, `${task} / ${platform}`)
      for (const [, file] of files) {
        await fs.access(path.resolve('../../foundations/apple/packages', platform, 'eplayground', file))
      }
    }
  }
})

test('Apple 付费功能全环境只使用 App Store Connect 商品', async () => {
  const apple = path.join(source, 'skills/Apple')
  for (const name of names) {
    const file = name === 'dwy-debug-build-run'
      ? path.join(source, 'skills/通用', name, 'references/apple.md')
      : path.join(apple, name, 'SKILL.md')
    const content = await fs.readFile(file, 'utf8')
    assert.match(content, /先提醒用户.*App Store Connect.*创建.*商品/, name)
    assert.match(content, /所有环境.*禁止.*模拟商品/, name)
    assert.doesNotMatch(content, /debugUnlockAll|EDeveloperUnlockRow/, name)
  }
  const guide = await fs.readFile(path.join(apple, 'dwy-apple-appkit/references/ui.md'), 'utf8')
  assert.match(guide, /TestFlight.*Sandbox.*Production/)
  assert.match(guide, /禁止.*\.storekit.*SKTestSession/)
  assert.match(guide, /displayPrice/)
  assert.match(guide, /XcodeTest.*Octane/)
})

test('Apple 开发技能可发现且引用的本地资料存在，旧规则不再作为独立规则分发', async () => {
  const skills = await scanSkills(source)
  const rules = await scanRules(source)
  assert.ok(!skills.some(skill => skill.name === 'dwy-macos-local-debug'))
  for (const name of names) {
    const skill = skills.find(item => item.name === name)
    assert.ok(skill, `缺少 ${name}`)
    const content = await fs.readFile(path.join(skill.sourcePath, 'SKILL.md'), 'utf8')
    assert.match(content, new RegExp(`name: ${name}`))
    for (const [, reference] of content.matchAll(/\]\(((?:references|scripts)\/[^)]+)\)/g)) {
      await fs.access(path.join(skill.sourcePath, reference.split('#')[0]))
    }
  }
  for (const name of ['dwy-swift-core.md', 'dwy-apple-layering.md', 'dwy-ios-layout-adaptation.md', 'dwy-ios-pitfalls.md']) {
    assert.ok(!rules.some(rule => rule.name === name), `旧规则仍被发现: ${name}`)
  }
})

test('Apple 技能经现有同步流程安装后附带资料和脚本可访问', async () => {
  const temp = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-apple-skills-'))
  try {
    const skills = (await scanSkills(source)).filter(item => names.includes(item.name))
    await copySkillsToProjectPlatforms({ projectDir: path.join(temp, 'project'), homeDir: path.join(temp, 'home'), platforms: ['codex'], skills })
    const debugScripts = path.join(temp, 'project', '.agents', 'skills', 'dwy-debug-build-run', 'scripts')
    for (const file of ['apple.md', 'macos.md', 'ios-simulator.md']) {
      await fs.access(path.join(debugScripts, '..', 'references', file))
    }
    await fs.access(path.join(debugScripts, 'build_debug.py'))
    await fs.access(path.join(debugScripts, 'ios_qa_device.py'))
    for (const skill of skills) {
      const entry = path.join(temp, 'project', '.agents', 'skills', skill.name)
      const content = await fs.readFile(path.join(entry, 'SKILL.md'), 'utf8')
      for (const [, reference] of content.matchAll(/\]\(((?:references|scripts)\/[^)]+)\)/g)) {
        await fs.access(path.join(entry, reference.split('#')[0]))
      }
    }
    assert.equal(skills.length, names.length)
  } finally {
    await fs.rm(temp, { recursive: true, force: true })
  }
})
