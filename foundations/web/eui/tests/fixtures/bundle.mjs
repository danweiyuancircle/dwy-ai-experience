/** 使用实际安装包构建最小页面，按最终输出模块检查首屏依赖。 */
import assert from 'node:assert/strict'
import { writeFileSync } from 'node:fs'
import { gzipSync } from 'node:zlib'
import tailwindcss from '@tailwindcss/vite'
import { build } from 'vite'

writeFileSync('theme.css', '@import "tailwindcss" source(none);\n@import "@dwydev/eui/theme";')
writeFileSync('blue.css', '@import "@dwydev/eui/blue/theme";')
for (const [name, code, excluded] of [
  ['blue', "import './blue.css'; import { EButton } from '@dwydev/eui/blue'; console.log(EButton)", /\/eui\/dist\/(components|admin|blue\/ui\/sidebar)\//],
  ['button', "import './theme.css'; import { EButton } from '@dwydev/eui'; console.log(EButton)", /\/(kit|admin|auth|payment|charts|motion|qrcode\.vue|axios|dayjs)\//],
  ['kit', "import { formatDateTime } from '@dwydev/eui/kit'; console.log(formatDateTime)", /\/(components|admin|auth|payment|reka-ui|lucide-vue-next|axios)\//],
  ['payment', "import { EPaymentDialog } from '@dwydev/eui/payment'; console.log(EPaymentDialog)", /\/(admin|auth)\//],
]) {
  writeFileSync('entry.js', code)
  const { output } = await build({
    configFile: false,
    logLevel: 'error',
    plugins: [tailwindcss()],
    build: { write: false, rolldownOptions: { input: 'entry.js' } },
  })
  const js = output.filter(file => file.type === 'chunk')
  const css = output.filter(file => file.fileName.endsWith('.css'))
  const modules = js.flatMap(file => Object.keys(file.modules))
  assert.ok(modules.some(id => id.includes('/eui/dist/')), name)
  assert.deepEqual(modules.filter(id => excluded.test(id)), [], name)
  if (name === 'kit') assert.equal(css.length, 0)
  if (name === 'blue') {
    assert.equal(css.length, 1)
    assert.match(css[0].source, /sidebar-wrapper/)
    assert.match(css[0].source, /theme-green/)
    assert.doesNotMatch(css[0].source, /admin-layout-content/)
  }
  if (name === 'button') {
    assert.equal(css.length, 1)
    assert.match(css[0].source, /admin-layout-content/)
  }
  console.log(name, 'gzip bytes', ...[js, css].map(files =>
    files.reduce((total, file) => total + gzipSync(file.code ?? file.source).length, 0)))
}
