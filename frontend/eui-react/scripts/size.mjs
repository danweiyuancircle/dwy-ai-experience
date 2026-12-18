/** 以消费站点的 Vite 生产构建检查实际保留的模块，避免依赖压缩后的符号名。 */
import { build } from 'vite'
import { resolve } from 'node:path'
import { gzipSync } from 'node:zlib'
import assert from 'node:assert/strict'

const root = resolve('../playground-react')
const id = resolve(root, 'eui-size-probe.js')
const cases = [
  ['EButton', '.', /sidebar\.js|admin\/|react-day-picker|date-fns|recharts|embla-carousel|react-resizable-panels|@base-ui|vaul|sonner|react-hook-form|cmdk|input-otp/],
  ['EDatePicker', '.', /recharts|embla-carousel|react-resizable-panels|vaul|@base-ui/],
  ['ECarousel', '.', /react-day-picker|date-fns|recharts|react-resizable-panels/],
  ['EConfirmDialog', '.', /react-day-picker|date-fns|recharts|@base-ui|embla-carousel/],
  ['EPaymentDialog', './payment', /react-day-picker|date-fns|recharts|@base-ui|embla-carousel/],
  ['EAdminShell', './admin', /react-day-picker|date-fns|recharts|embla-carousel/],
  ['EChart', './charts', /react-day-picker|embla-carousel|react-resizable-panels/],
]
for (const [component, entry, forbidden] of cases) {
  const code = `
    import { createRoot } from 'react-dom/client'
    import { createElement } from 'react'
    import { ${component} } from '@dwydev/eui-react${entry.slice(1)}'
    import '@dwydev/eui-react/theme'
    createRoot(document.body).render(createElement(${component}, window.props))
  `
  const { output } = await build({
    configFile: false, root, logLevel: 'silent',
    plugins: [{
      name: 'eui-consumer',
      resolveId(source) { if (source === id) return id },
      load(path) { if (path === id) return code },
    }],
    build: { write: false, rolldownOptions: { input: id } },
  })
  let js = 0, css = 0
  for (const item of output) {
    if (item.type === 'asset') {
      if (item.fileName.endsWith('.css')) css += gzipSync(item.source).length
      continue
    }
    js += gzipSync(item.code).length
    for (const [path, mod] of Object.entries(item.modules)) {
      if (!mod.renderedLength) continue
      const module = path.split('node_modules/').pop()
      assert.doesNotMatch(module, forbidden, component + ' 引入了无关模块 ' + module)
    }
  }
  assert.ok(js && css)
  console.log(component, 'gzip bytes', { js, css })
}
