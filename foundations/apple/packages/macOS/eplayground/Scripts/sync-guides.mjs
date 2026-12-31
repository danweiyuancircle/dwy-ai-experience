// 在开发机从仓库文档与真实示例生成离线阅读资源。运行时不需要 Node 或 Markdown 依赖。
import { createRequire } from 'node:module'
import { mkdirSync, readFileSync, readdirSync, unlinkSync, writeFileSync } from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const moduleRoot = fileURLToPath(new URL('..', import.meta.url))
const root = path.resolve(moduleRoot, '../../../../..')
const ios = process.argv.includes('--ios')
const output = path.join(ios ? path.join(root, 'foundations/apple/packages/iOS/eplayground') : moduleRoot, 'Resources/Guides')
const require = createRequire(path.join(root, 'foundations/web/playground/package.json'))
const MarkdownIt = require('markdown-it')
const md = new MarkdownIt({ html: false })
const escape = md.utils.escapeHtml
const check = process.argv.includes('--check')
const files = new Map()
const guides = []

function add(group, source, title) {
  const content = readFileSync(path.join(root, source), 'utf8')
  const name = title ?? content.match(/^#\s+(.+)$/m)?.[1]
  if (!name) throw Error(`Missing title in ${source}`)
  // 仓库分层后保留既有离线文件名和页内跳转目标。
  const file = source.replace(/^(?:foundations|tools)\//, '').replaceAll('/', '_') + '.html'
  guides.push({ source, title: name, group, file, content })
}

function host(source) {
  const platform = /^(Motion|OfflineSync|Permissions)\//.test(source) ? 'Shared' : ios ? 'iOS' : 'macOS'
  return `foundations/apple/packages/${platform}/eplayground/Hosts/${source}`
}

if (ios) {
  add('guides', 'docs/apple-auth-integration.md')
  for (const file of ['IOS_DESIGN_SYSTEM', 'COMPONENT_SPECIFICATIONS', 'DESIGN_SYSTEMS', 'DESIGN_CONFIGURATION', 'DESIGN_TOKENS', 'MOTION',
    'Permissions', 'EMAIL_PASSWORD_AUTH', 'APPLE_AUTH', 'GOOGLE_AUTH', 'SYNC_CORE',
    'ICLOUD_SYNC_INTEGRATION', 'ARCHITECTURE', 'LAYERING']) add('guides', `foundations/apple/Docs/${file}.md`)
  for (const name of ['IOSControls', 'EmailPasswordAuth', 'OfflineSync', 'Permissions', 'Motion']) {
    add('examples', host(`${name}/README.md`))
  }
  for (const [source, title] of [
    ['IOSControls/PlaygroundApp/IOSPlaygroundApp.swift', '嵌入 iOS Playground'],
    ['EmailPasswordAuth/EmailPasswordAuthApp.swift', '邮箱认证接入源码'],
    ['Motion/MotionGalleryApp.swift', 'SwiftUI 动效示例源码'],
    ['Permissions/PermissionsApp.swift', '权限宿主示例源码'],
  ]) add('examples', host(source), title)
} else {
  for (const [file, title] of [
    ['Mac-Business-Kit', 'macOS 业务组件接入'], ['MACOS_DESIGN_SYSTEM'], ['MAC_CONTROLS'],
    ['MAC_FILE_BROWSER', 'macOS 文件浏览器'], ['Mac-Shared-Compositions'], ['Mac-Platform-Dialogs'], ['COMPONENT_SPECIFICATIONS'],
    ['DESIGN_CONFIGURATION'], ['DESIGN_TOKENS'], ['DESIGN_SYSTEMS'], ['MOTION'],
    ['LAYERING'], ['ARCHITECTURE'], ['Permissions'], ['SYNC_CORE'], ['ICLOUD_SYNC_INTEGRATION']
  ]) add('guides', `foundations/apple/Docs/${file}.md`, title)
  add('guides', 'tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/references/presentations.md')
  add('guides', 'foundations/apple/packages/macOS/eplayground/README.md', '嵌入 macOS Playground')
  for (const name of ['MacControls', 'MacGoogleAuth', 'OfflineSync', 'Permissions', 'Motion']) {
    add('examples', host(`${name}/README.md`))
  }
  for (const [source, title] of [
    ['MacControls/Sources/MacControlsGallery/MacControlsGallery.swift', 'Playground 主窗口、设置与系统菜单栏'],
    ['MacBusiness/Sources/MacBusinessGallery/MacBusinessGallery.swift', '业务组件宿主示例'],
    ['MacBusiness/Sources/MacBusinessGallery/GalleryAccount.swift', '业务示例的账号状态'],
    ['MacBusiness/Sources/MacBusinessGallery/GalleryFiles.swift', '文件浏览器与临时目录示例'],
    ['Motion/MotionGalleryApp.swift', 'SwiftUI 动效示例源码'],
    ['Permissions/PermissionsApp.swift', '权限宿主示例源码'],
  ]) add('examples', host(source), title)

}
add('examples', host('Permissions/project.yml'), '权限示例 · XcodeGen 与 SwiftPM 配置')
const bySource = new Map(guides.map(guide => [guide.source, guide]))
const originalCode = md.renderer.rules.code_inline
md.renderer.rules.code_inline = (tokens, index, options, env, renderer) => {
  const code = originalCode(tokens, index, options, env, renderer)
  const target = bySource.get(tokens[index].content)
  return target ? `<a href="${escape(target.file)}">${code}</a>` : code
}
md.renderer.rules.link_open = (tokens, index, options, env, renderer) => {
  const token = tokens[index]
  const href = token.attrGet('href')
  if (href && !/^(?:[a-z]+:|#)/i.test(href)) {
    const [file, anchor] = href.split('#')
    const source = path.posix.normalize(path.posix.join(path.posix.dirname(env.source), decodeURIComponent(file)))
    const target = bySource.get(source)
    if (!target) throw Error(`Unbundled relative link in ${env.source}: ${href}`)
    token.attrSet('href', target.file + (anchor ? '#' + anchor : ''))
  }
  return renderer.renderToken(tokens, index, options)
}
md.renderer.rules.heading_open = (tokens, index, options, env, renderer) => {
  const title = tokens[index + 1].children.map(token => token.content).join('')
  const base = title.toLowerCase().replace(/[^\p{L}\p{N}_\s-]/gu, '').replace(/\s+/g, '-')
  let id = base
  for (let suffix = 1; env.ids.has(id); suffix++) id = `${base}-${suffix}`
  env.ids.add(id)
  tokens[index].attrSet('id', id)
  return renderer.renderToken(tokens, index, options)
}
for (const guide of guides) {
  const { source, content, title } = guide
  const text = !source.endsWith('.md')
    ? `<h1>${escape(title)}</h1><pre><code>${escape(content)}</code></pre>`
    : md.render(content, { source, ids: new Set() })
  files.set(guide.file, `<!doctype html><html lang="zh-Hans"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'self'"><link rel="stylesheet" href="reader.css"><title>${escape(title)}</title><main>${text}</main></html>\n`)
}
files.set('reader.css', `
:root { color-scheme: light dark; font: -apple-system-body; }
body { margin: 0 auto; max-width: 72em; padding: 0 20px 32px; line-height: 1.65; overflow-wrap: anywhere; }
h1, h2, h3 { line-height: 1.35; } h1 { font-size: 1.6em; } h2 { font-size: 1.28em; margin-top: 1.7em; }
a { color: LinkText; } pre, table { display: block; overflow: auto; } code { font: 0.94em ui-monospace, monospace; }
pre { padding: 12px; background: color-mix(in srgb, currentColor 5%, transparent); border-radius: 8px; }
th, td { padding: 4px 8px; text-align: start; border-bottom: 1px solid color-mix(in srgb, currentColor 18%, transparent); }
blockquote { margin-inline-start: 0; padding-inline-start: 12px; border-inline-start: 2px solid GrayText; }
`.trim() + '\n')
files.set('index.json', JSON.stringify(guides.map(({source, title, group, file, content}) =>
  ({ source, title, group, file, text: content })), null, 2) + '\n')

if (!check) mkdirSync(output, { recursive: true })
for (const [name, value] of files) {
  const target = path.join(output, name)
  if (check) {
    if (readFileSync(target, 'utf8') !== value) throw Error(`Stale guide resource: ${name}`)
  } else {
    writeFileSync(target, value)
  }
}
for (const name of readdirSync(output)) {
  if (files.has(name)) continue
  if (check) throw Error(`Unexpected guide resource: ${name}`)
  unlinkSync(path.join(output, name))
}
console.log(`Validated ${guides.length} offline integration guides and examples.`)
