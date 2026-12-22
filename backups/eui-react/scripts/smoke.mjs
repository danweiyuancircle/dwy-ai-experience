/** 在工作区外安装真实包，验证独立站点不需要 Vue、Tailwind 插件或源码别名。 */
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { gzipSync } from 'node:zlib'

const archive = process.argv.includes('--starter')
const dir = mkdtempSync(join(tmpdir(), 'eui-react-site-'))
const pkg = JSON.parse(readFileSync('package.json', 'utf8'))
const run = (...args) => execFileSync('pnpm', args, { cwd: dir, stdio: 'inherit' })
try {
  execFileSync('pnpm', ['pack', '--pack-destination', dir])
  const deps = ['react', 'react-dom', '@types/react', '@types/react-dom', 'typescript', 'vite']
  writeFileSync(join(dir, 'package.json'), JSON.stringify({
    name: 'eui-website', private: true, type: 'module',
    scripts: {dev:'vite',build:'tsc --noEmit && vite build'}, packageManager: 'pnpm@10.19.0',
    dependencies: {
      [pkg.name]: 'file:./dwydev-eui-react-' + pkg.version + '.tgz',
      ...Object.fromEntries(deps.map(name => [name, pkg.devDependencies[name]])),
    },
  }))
  run('install', '--ignore-scripts', '--prefer-offline')
  assert.doesNotMatch(readFileSync(join(dir, 'pnpm-lock.yaml'), 'utf8'), /\b(?:vue|reka-ui|@vueuse\/core)@/)
  writeFileSync(join(dir, 'index.html'), '<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Folio Press</title><div id="root"></div><script type="module" src="/main.tsx"></script></html>')
  writeFileSync(join(dir, 'main.tsx'), `
    import { createRoot } from 'react-dom/client'
    import { EButton, EConfigProvider } from '@dwydev/eui-react'
    import '@dwydev/eui-react/theme'
    createRoot(document.getElementById("root")!).render(
      <EConfigProvider><EButton>独立网站</EButton></EConfigProvider>
    )
  `)
  writeFileSync(join(dir, 'tsconfig.json'), JSON.stringify({
    compilerOptions: { strict: true, target: 'ES2022', module: 'ESNext', moduleResolution: 'bundler', jsx: 'react-jsx' },
  }))
  writeFileSync(join(dir, 'entries.ts'), Object.keys(pkg.exports).filter(k => k !== './theme')
    .map(k => "export * as " + (k === '.' ? 'ui' : k.slice(2)) + " from '" + pkg.name + k.slice(1) + "'").join('\n'))
  run('exec', 'tsc', '--noEmit')
  run('exec', 'vite', 'build')
  const assets = join(dir, 'dist/assets')
  for (const ext of ['js', 'css']) {
    const files = readdirSync(assets).filter(file => file.endsWith('.' + ext))
    assert.ok(files.length)
    const content = files.map(file => readFileSync(join(assets, file), 'utf8')).join('')
    if (ext === 'css') assert.match(content, /--background:/)
    else assert.doesNotMatch(content, /支付订单|验证码已发送|axios\/lib|vue-router|react-day-picker|rdp-month|recharts-wrapper|emblaCarousel/)
    console.log(ext, 'bytes:', Buffer.byteLength(content), 'gzip:', gzipSync(content).length)
  }
  execFileSync(process.execPath, ['--input-type=module', '-e', `
    import assert from 'node:assert/strict'
    import { createElement } from 'react'
    import { renderToStaticMarkup } from 'react-dom/server'
    import { EButton } from '@dwydev/eui-react'
    import { isEmail } from '@dwydev/eui-react/core'
    assert.ok(isEmail('test@example.org'))
    assert.match(renderToStaticMarkup(createElement(EButton, {}, '独立网站')), /独立网站/)
    await Promise.all(['auth','payment','motion','charts','admin'].map(name => import('@dwydev/eui-react/' + name)))
  `], { cwd: dir, stdio: 'inherit' })
  // 第二次构建用 Playground 提供给用户复制的完整源码，独立验证 Tailwind 扫描。
  run('add', '--ignore-scripts', '--prefer-offline',
    'tailwindcss@' + pkg.devDependencies.tailwindcss, '@tailwindcss/vite@' + pkg.devDependencies['@tailwindcss/vite'])
  writeFileSync(join(dir, 'App.tsx'), readFileSync('../playground-react/src/examples/studio.tsx'))
  writeFileSync(join(dir, 'site.css'), '@import "tailwindcss";')
  writeFileSync(join(dir, 'vite.config.mjs'), "import tw from '@tailwindcss/vite'; export default { plugins: [tw()] }")
  writeFileSync(join(dir, 'main.tsx'), `
    import { createRoot } from 'react-dom/client'
    import App from './App'
    import './site.css'
    createRoot(document.getElementById('root')!).render(<App />)
  `)
  run('exec', 'tsc', '--noEmit')
  run('exec', 'vite', 'build')
  if (archive) {
    const output = join(process.cwd(), '../../dist/eui-react')
    mkdirSync(output, { recursive: true })
    const target = join(output, 'eui-website-' + pkg.version + '.zip')
    execFileSync('zip', ['-q', join(dir, 'site.zip'), 'App.tsx', 'main.tsx', 'site.css', 'index.html',
      'package.json', 'pnpm-lock.yaml', 'tsconfig.json', 'vite.config.mjs', 'dwydev-eui-react-' + pkg.version + '.tgz'], { cwd: dir })
    writeFileSync(target, readFileSync(join(dir, 'site.zip')))
    console.log(target)
  }
} finally {
  rmSync(dir, { recursive: true, force: true })
}
