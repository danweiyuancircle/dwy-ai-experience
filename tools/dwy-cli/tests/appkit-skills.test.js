import test from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs/promises'
import path from 'node:path'
import os from 'node:os'
import { fileURLToPath } from 'node:url'
import { scanSkills } from '../src/sync.js'
import { prepareSharedSkills } from '../src/skill-store.js'
import { copySkillsToProjectPlatforms } from '../src/sync-global-skills.js'

const source = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../templates/ai-tools')
const retired = ['dwy-eapi', 'dwy-auth', 'dwy-payment', 'dwy-notify', 'dwy-webhooks', 'dwy-apple-notify',
  'dwy-email-notify', 'dwy-wechatpay-notify', 'dwy-device-fingerprint', 'dwy-eui', 'dwy-ekit', 'dwy-admin-kit', 'dwy-auth-web']

test('项目审计与开发评审均按实际接入的基础库检查单处绕用', async () => {
  for (const [skill, guide] of [['dwy-audit', 'applicable-checks'], ['dwy-dev', 'review-guide']]) {
    const root = path.join(source, 'skills/通用', skill)
    const entry = await fs.readFile(path.join(root, 'SKILL.md'), 'utf8')
    assert.ok(entry.includes(`references/${guide}.md`))
    assert.match(entry, /接入.*必须.*规范/)
    const checks = await fs.readFile(path.join(root, 'references', guide + '.md'), 'utf8')
    for (const name of ['dwy-vue-appkit', 'dwy-apple-appkit', 'dwy-python-appkit', 'dwy-go-appkit', 'dwy-flutter-appkit']) {
      assert.ok(checks.includes(name), `${skill} 缺少 ${name}`)
    }
    assert.match(checks, /实际解析版本/)
    assert.match(checks, /未接入.*不强制引入/)
    assert.match(checks, /一处.*违规/)
    assert.match(checks, /第三方.*包装/)
    assert.match(checks, /公开 API.*迁移/)
    assert.match(checks, /业务组件.*命名/)
    assert.match(checks, /原生.*布局/)
  }
})

test('通用和平台规范通过 AppKit 分派，不指定消费项目的基础库产品', async () => {
  const root = path.join(source, 'skills')
  const ui = await fs.readFile(path.join(root, '通用/dwy-ui/SKILL.md'), 'utf8')
  for (const name of ['dwy-apple-appkit', 'dwy-vue-appkit', 'dwy-flutter-appkit']) {
    assert.ok(ui.includes(name), name)
  }
  for (const group of ['通用', 'Apple', 'Vue', 'Python', 'Go', 'Flutter', '数据库', '发布发版']) {
    const directory = path.join(root, group)
    for (const file of await fs.readdir(directory, { recursive: true })) {
      if (!file.endsWith('.md') || file.split(path.sep)[0].endsWith('-appkit')) continue
      const text = await fs.readFile(path.join(directory, file), 'utf8')
      if (file.endsWith('SKILL.md') && ['Apple', 'Vue', 'Python', 'Go', 'Flutter'].includes(group)) {
        assert.ok(text.includes(`dwy-${group.toLowerCase()}-appkit`), file)
      }
      assert.doesNotMatch(text, /\b(?:EMacUI|EIOSUI|EMacKit|EIosKit|ESharedKit|EUI|EKit|EAdmin|EAuth|dwyeapi|dwy_design)\b|@dwydev\/|foundations\/backend-go/, file)
    }
  }
})

test('任务管理按通用 Skill 分发，Codex 安装后仅允许显式调用', async t => {
  const skill = (await scanSkills(source)).find(item => item.name === 'dwy-task')
  assert.equal(skill?.category, '通用')
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-task-'))
  t.after(() => fs.rm(root, { recursive: true, force: true }))
  const projectDir = path.join(root, 'project')
  await copySkillsToProjectPlatforms({ projectDir, homeDir: path.join(root, 'home'), platforms: ['codex'], skills: [skill] })
  const installed = path.join(projectDir, '.agents/skills', skill.name)
  const policy = await fs.readFile(path.join(installed, 'agents/openai.yaml'), 'utf8')
  assert.match(policy, /^policy:\n  allow_implicit_invocation: false$/m)
  const entry = await fs.readFile(path.join(installed, 'SKILL.md'), 'utf8')
  assert.match(entry, /dwy-dev/)
  assert.match(entry, /默认手动模式/)
  assert.match(entry, /常规需求、重构、性能优化.*用户确认/)
  assert.match(entry, /自动模式.*自主决策.*无需逐项确认/)
  assert.match(entry, /第一阶段.*主代理独立分析[\s\S]*不派发子代理[\s\S]*第二阶段.*并行调度[\s\S]*第三阶段.*统一验收/)
  assert.match(entry, /两种模式.*Subagent/)
  assert.match(entry, /先派发可执行项.*逐项讨论/)
  assert.match(entry, /执行授权包含.*自有基础库.*提交、推送和发布.*无需再次询问/)
  assert.match(entry, /本地升级依赖并回归.*不包含应用的提交、推送或发布/)
  const records = await fs.readFile(path.join(installed, 'references/records.md'), 'utf8')
  assert.match(records, /同一计划.*恢复原模式/)
  await assert.rejects(fs.access(path.join(projectDir, '.dwy/task-management')), { code: 'ENOENT' })
})

test('项目审计按范围并行，开发评审覆盖相同的风险检查', async () => {
  const read = file => fs.readFile(path.join(source, 'skills/通用', file), 'utf8')
  const audit = await read('dwy-audit/SKILL.md')
  for (const check of ['只读子代理', '并行', '禁止递归', '串行', '入口 × 六项检查', '复核', '去重', '未覆盖']) {
    assert.ok(audit.includes(check), check)
  }
  assert.match(await read('dwy-audit/agents/openai.yaml'), /allow_implicit_invocation: false/)
  for (const file of ['dwy-audit/references/architecture.md', 'dwy-dev/references/review-guide.md']) {
    const guide = await read(file)
    for (const check of ['越权', '性能', '兼容分支', '回流', '待验证']) {
      assert.ok(guide.includes(check), file + ' 缺少 ' + check)
    }
  }
})

test('E 系列 UI 约束覆盖页面、业务组件及基础组件', async () => {
  for (const platform of ['Vue', 'Apple', 'Flutter']) {
    const file = path.join(source, 'skills', platform, 'dwy-' + platform.toLowerCase() + '-appkit', 'SKILL.md')
    assert.match(await fs.readFile(file, 'utf8'), /页面.*业务组件.*基础组件.*`E` \+ PascalCase/)
  }
  const vue = await fs.readFile(path.join(source, 'skills/Vue/dwy-vue-appkit/references/dwy-vue-base-lib.md'), 'utf8')
  assert.doesNotMatch(vue, /原生 HTML 可用于布局和内容语义/)
})

test('Vue 开发入口指向现有能力，后台与认证场景可定位到包和公开组件', async () => {
  const read = name => fs.readFile(path.join(source, 'skills/Vue', name, 'SKILL.md'), 'utf8')
  for (const name of ['dwy-vue-stack', 'dwy-vue-architecture', 'dwy-vue']) {
    assert.match(await read(name), /dwy-vue-appkit/)
  }
  const guide = await read('dwy-vue-appkit')
  for (const entry of ['@dwydev/eui', '@dwydev/eui/kit', '@dwydev/eui/admin/components', '@dwydev/eui/auth',
    'EListToolbar', 'EPageTable', 'EAccountSummary', 'ESettingsRow', 'EAdminLogin']) {
    assert.ok(guide.includes(entry), entry)
  }
})

test('Python 和 Vue 基础库仅保留统一入口，接入资料随安装分发且引用有效', async t => {
  const skills = await scanSkills(source)
  for (const name of retired) assert.ok(!skills.some(skill => skill.name === name), `旧入口仍可发现：${name}`)
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-appkit-skills-'))
  t.after(() => fs.rm(root, { recursive: true, force: true }))
  async function checkReferences(dir) {
    for (const entry of await fs.readdir(dir, { withFileTypes: true })) {
      const file = path.join(dir, entry.name)
      if (entry.isDirectory()) await checkReferences(file)
      else if (entry.name.endsWith('.md')) {
        const content = await fs.readFile(file, 'utf8')
        assert.doesNotMatch(content, /@dwydev\/(?:ekit|eadmin|eauth|epayment|admin-kit)\b|\bdwy[-_](?:auth|payment|notify|webhooks|device|apple[-_]notify|email[-_]notify|wechatpay[-_]notify)\b/, file)
        for (const [, link] of content.matchAll(/\]\(([^)#]+\.md)(?:#[^)]*)?\)/g)) {
          if (!/^https?:/.test(link)) await fs.access(path.resolve(dir, link))
        }
      }
    }
  }
  for (const [name, documents, baseline] of [
    ['dwy-python-appkit', ['eapi/guide.md', 'auth/guide.md', 'payment/guide.md', 'notify/guide.md'], 'dwyeapi 0.16.0'],
    ['dwy-vue-appkit', ['eui/guide.md', 'ekit/guide.md', 'eadmin/guide.md', 'eauth/guide.md', 'payment/guide.md'], 'EUI 4.0.0'],
  ]) {
    const skill = skills.find(item => item.name === name)
    assert.ok(skill, `缺少 ${name}`)
    const projectDir = path.join(root, name)
    const homeDir = path.join(root, 'home')
    await copySkillsToProjectPlatforms({ projectDir, homeDir, platforms: ['codex'], skills: [skill] })
    const installed = path.join(projectDir, '.agents/skills', name)
    assert.ok((await fs.readFile(path.join(installed, 'SKILL.md'), 'utf8')).includes(baseline))
    for (const document of documents) await fs.access(path.join(installed, 'references', document))
    const refs = path.join(installed, 'references')
    const index = await fs.readFile(path.join(refs, 'version-resolution.md'), 'utf8')
    assert.ok(index.includes(baseline), name)
    if (name === 'dwy-vue-appkit') {
      assert.match(index, /^\| EUI 4\.0\.0 .*4\.x .*\(eui\/guide\.md\)/m)
      assert.match(index, /^\| EUI 5\.0\.x .*\(eui\/v5\.md#默认入口与组件变化\).*无 AI 子入口/m)
      assert.match(index, /^\| EUI 5\.1\.x .*\(eui\/v5\.md#ai-组件\)/m)
      assert.match(index, /^\| EUI 5\.2\.0 起的 5\.x .*\(eui\/v5\.md#从-51x-升级到-520\)/m)
      const migration = await fs.readFile(path.join(refs, 'eui/v5.md'), 'utf8')
      for (const entry of ['@dwydev/eui/blue/theme', '@dwydev/eui/theme', '@dwydev/eui/auth/account', '@dwydev/eui/management', '@dwydev/eui/shell']) {
        assert.ok(migration.includes(entry), entry)
      }
    }
    const retiredDirs = name === 'dwy-vue-appkit'
      ? ['eui/v1', 'eui/v2', 'eui/v3', 'eadmin/v0']
      : ['eapi/v0', 'auth/v0', 'payment/v0', 'notify/v0', 'device-fingerprint/v0',
          'webhooks/v0', 'apple-notify/v0', 'email-notify/v0', 'wechatpay-notify/v0']
    const stale = path.join(refs, retiredDirs[0])
    await fs.mkdir(stale, { recursive: true })
    await fs.writeFile(path.join(stale, 'index.md'), '历史版本')
    await prepareSharedSkills({ skills: [skill], homeDir })
    for (const dir of retiredDirs) await assert.rejects(fs.access(path.join(refs, dir)), { code: 'ENOENT' })
    await checkReferences(installed)
  }
})
