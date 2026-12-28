import { readFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import ts from 'typescript'

const root = new URL('../', import.meta.url)
const pkg = JSON.parse(readFileSync(new URL('package.json', root), 'utf8'))

/** 从源码读取公开导出，不加载业务模块，也不依赖可能过期的 dist。 */
export function publicApi() {
  const modules = Object.entries(pkg.exports).map(([entry, target]) => {
    const path = pkg.name + entry.slice(1)
    if (typeof target === 'string') return { path, css: target.split('/').at(-1) }
    // account-ui 的源码与发布目录不同，和 vite.config.ts 的入口保持一致。
    const src = target.import.replace('./dist/', 'src/').replace('/auth/account/', '/auth/account-ui/').replace(/\.js$/, '.ts')
    return { path, file: fileURLToPath(new URL(src, root)) }
  })
  const program = ts.createProgram(modules.flatMap(m => m.file ? [m.file] : []), {
    moduleResolution: ts.ModuleResolutionKind.Bundler, module: ts.ModuleKind.ESNext,
    noLib: true, types: [], baseUrl: fileURLToPath(root), paths: { '@/*': ['src/*'] },
  })
  const checker = program.getTypeChecker()
  return modules.map(({ path, file, css }) => {
    if (css) return { path, items: [{ name: css, kind: '样式' }] }
    const source = program.getSourceFile(file)
    if (!source) throw Error('找不到公开入口 ' + path)
    const items = checker.getExportsOfModule(checker.getSymbolAtLocation(source)).map(symbol => {
      const name = symbol.name
      const target = symbol.flags & ts.SymbolFlags.Alias ? checker.getAliasedSymbol(symbol) : symbol
      const kind = checker.getTypeOnlyAliasDeclaration(symbol) || target.flags & (ts.SymbolFlags.Interface | ts.SymbolFlags.TypeAlias)
        ? '类型' : /^E[A-Z]/.test(name) ? '组件' : target.flags & ts.SymbolFlags.Function ? '函数' : '导出'
      const description = ts.displayPartsToString(target.getDocumentationComment(checker)).split('\n')[0].slice(0, 180)
      return { name, kind, description }
    }).sort((a, b) => a.name.localeCompare(b.name))
    return { path, items }
  })
}
