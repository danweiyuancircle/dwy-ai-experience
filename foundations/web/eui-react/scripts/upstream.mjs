/** 仅库维护者运行。官方目录由 CLI 写入，EUI 适配器不在同步范围内。 */
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { readFileSync, readdirSync, writeFileSync } from 'node:fs'
import assert from 'node:assert/strict'

const [mode, ...requested] = process.argv.slice(2)
const read = file => JSON.parse(readFileSync(file, 'utf8'))
const write = (file, value) => writeFileSync(file, JSON.stringify(value, null, 2) + '\n')
const snapshot = () => Object.fromEntries(readdirSync('src/ui').filter(f => f.endsWith('.tsx')).sort()
  .map(file => [file.slice(0, -4), createHash('sha256').update(readFileSync('src/ui/' + file)).digest('hex')]))
const mobileHook = () => createHash('sha256').update(readFileSync('src/hooks/use-mobile.ts')).digest('hex')
const file = 'upstream.json'
const pkg = read('package.json')
const source = read(file)
const names = requested.length ? requested : Object.keys(source.components)
for (const name of names) assert.ok(Object.hasOwn(source.components, name), '未知组件 ' + name)

if (mode === 'verify' || mode === 'update') assert.equal(mobileHook(), source.mobileHook, '官方 use-mobile 已变动')
if (mode === 'verify') {
  assert.equal(source.cli, pkg.devDependencies.shadcn)
  assert.deepEqual(snapshot(), source.components, '上游文件已发生变化，请通过 ui:update 同步')
  for (const [name, version] of Object.entries(pkg.dependencies)) {
    assert.equal(version, read('node_modules/' + name + '/package.json').version, name + ' 必须锁定实际安装版本')
  }
  console.log('已核实官方文件和直接依赖版本', names.length)
} else {
  const flags = { check: ['--dry-run'], diff: ['--diff'], update: ['--overwrite', '--yes'] }
  assert.ok(Object.hasOwn(flags, mode))
  if (mode === 'update') assert.deepEqual(snapshot(), source.components, '同步前先处理官方目录中的本地改动')
  execFileSync('shadcn', ['add', ...names, ...flags[mode]], {
    stdio: 'inherit', env: { ...process.env, npm_config_ignore_scripts: 'true', npm_config_save_exact: 'true' },
  })
  if (mode === 'update') {
    const next = read('package.json')
    for (const name of Object.keys(next.dependencies)) {
      next.dependencies[name] = read('node_modules/' + name + '/package.json').version
    }
    write('package.json', next)
    execFileSync('pnpm', ['install', '--lockfile-only', '--ignore-scripts'], { stdio: 'inherit' })
    write(file, { cli: next.devDependencies.shadcn, mobileHook: mobileHook(), components: snapshot() })
  }
}
