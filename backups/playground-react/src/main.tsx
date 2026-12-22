import { lazy, StrictMode, Suspense, useEffect, useState, type ComponentType } from 'react'
import { createRoot } from 'react-dom/client'
import { ArrowLeft, ArrowRight, Check, ChevronRight, Copy, Layers2, Menu, Moon, Search, Sun } from '@dwydev/eui-react/icons'
import { EButton, ECodeBlock, EConfigProvider, EDialog, EInput, EKbd, ESpinner, useTheme, useToast } from '@dwydev/eui-react'
import '@dwydev/eui-react/theme'
import './style.css'
import { catalog } from './catalog'

const Admin = lazy(() => import('./admin/EAdmin'))
const demos = import.meta.glob<{ default: ComponentType }>('./examples/*.tsx')
const sources = import.meta.glob<string>('./examples/*.tsx', { query: '?raw', import: 'default' })
const pages = catalog.map(([id, group, title, description, components]) => {
  const path = `./examples/${id}.tsx`
  const Demo = id === 'studio'
    ? lazy(async () => ({ default: (await import('./examples/studio')).EStudio }))
    : id === 'provider' ? lazy(async () => ({default: (await import('./examples/provider')).EProviderPreview}))
    : id === 'admin-shell' ? lazy(async () => ({default: (await import('./examples/admin-shell')).EAdminShellPreview}))
    : lazy(demos[path])
  return { id, group, title, description, components, Demo, source: sources[path] }
})
const current = () => pages.find(page => page.id === location.hash.slice(1)) ?? pages.find(p => p.id === 'studio')!

function EExample({ page }: { page: typeof pages[number] }) {
  const [code, setCode] = useState(false)
  const [source, setSource] = useState('')
  const [copied, setCopied] = useState(false)
  const toast = useToast()
  useEffect(() => {
    page.source().then(setSource, () => toast('示例源码加载失败，请刷新重试', 'error'))
  }, [page, toast])
  useEffect(() => {
    if (!copied) return
    const timer = window.setTimeout(() => setCopied(false), 1800)
    return () => window.clearTimeout(timer)
  }, [copied])
  async function copy() {
    try {
      await navigator.clipboard.writeText(source)
      setCopied(true)
    } catch {
      setCode(true)
      toast('浏览器无法访问剪贴板，请手动复制', 'error')
    }
  }

  return <>
    <div className="mb-4 flex items-center justify-between border-b">
      <div className="flex gap-5">
        {['预览', '源码'].map((title, index) =>
          <button key={title} aria-pressed={code === Boolean(index)} onClick={() => setCode(Boolean(index))}
            className="-mb-px border-b-2 border-transparent py-3 text-sm font-medium text-muted-foreground aria-pressed:border-foreground aria-pressed:text-foreground">
            {title}
          </button>)}
      </div>
      <EButton size="sm" variant="outline" disabled={!source} onClick={copy}>
        {copied ? <Check /> : <Copy />}{copied ? '已复制' : page.id === 'studio' ? '复制完整 App.tsx' : '复制代码'}
      </EButton>
    </div>
    <div hidden={code} className="rounded-xl border">
      <div className={page.id === 'studio' ? '' : 'grid min-h-80 grid-cols-1 place-items-center p-4 sm:p-8 xl:p-12'}>
        <Suspense fallback={<ESpinner />}><page.Demo /></Suspense>
      </div>
    </div>
    {code && <pre tabIndex={0} className="max-h-[68vh] overflow-auto rounded-xl bg-muted p-5 text-[13px] leading-6"><code>{source}</code></pre>}
  </>
}

function EPlayground() {
  const [route, setRoute] = useState(location.hash)
  const page = current()
  const admin = route === '#admin' || route.startsWith('#admin/')
  const [search, setSearch] = useState(false)
  const [query, setQuery] = useState('')
  const { setTheme } = useTheme()
  const index = pages.indexOf(page)
  const matches = pages.filter(p => [p.id, p.group, p.title, p.components].join(' ').toLowerCase().includes(query.trim().toLowerCase()))
  useEffect(() => {
    function navigate() {
      setRoute(location.hash)
      setSearch(false)
      window.scrollTo(0, 0)
    }
    function shortcuts(event: KeyboardEvent) {
      if (!location.hash.startsWith('#admin/') && location.hash !== '#admin' && (event.ctrlKey || event.metaKey) && event.key.toLowerCase() === 'k') {
        event.preventDefault()
        setSearch(true)
      }
    }
    window.addEventListener('hashchange', navigate)
    window.addEventListener('keydown', shortcuts)
    return () => {
      window.removeEventListener('hashchange', navigate)
      window.removeEventListener('keydown', shortcuts)
    }
  }, [])
  useEffect(() => {
    document.title = (admin ? 'AI Quanta 后台' : page.title) + ' · EUI React'
    if (!admin) document.querySelector('aside a[aria-current="page"]')?.scrollIntoView({block:"nearest"})
    if (!search) setQuery('')
  }, [admin, page, search])

  if (admin) return <Suspense fallback={<ESpinner/>}><Admin route={route.slice(1)}/></Suspense>

  return <>
    <header className="sticky top-0 z-20 border-b bg-background/95 backdrop-blur">
      <div className="mx-auto flex h-15 max-w-[1440px] items-center gap-2 px-4 lg:px-8">
        <a href="#studio" className="flex items-center gap-2 text-base font-semibold tracking-tight"><Layers2 className="size-5"/> EUI React</a>
        <span className="ml-3 hidden border-l pl-5 text-sm text-muted-foreground sm:block">Playground</span>
        <EButton className="ml-auto md:hidden" variant="ghost" size="icon" aria-label="导航与搜索" onClick={() => setSearch(true)}><Menu /></EButton>
        <EButton className="ml-auto hidden w-60 justify-start text-muted-foreground md:flex" variant="outline" onClick={() => setSearch(true)}>
          <Search />搜索组件…<EKbd className="ml-auto">⌘ K</EKbd>
        </EButton>
        <EButton size="icon" variant="ghost" aria-label="切换明暗主题"
          onClick={() => setTheme(document.documentElement.classList.contains('dark') ? 'light' : 'dark')}>
          <Sun className="hidden dark:block" /><Moon className="dark:hidden"/>
        </EButton>
      </div>
    </header>
    <EDialog open={search} onOpenChange={setSearch} title="搜索组件">
      <EInput aria-label="关键词" autoFocus placeholder="组件名或关键词…" value={query} onChange={event => setQuery(event.target.value)}
        onKeyDown={event => {
          if (event.key === 'Enter' && !event.nativeEvent.isComposing && matches.length) {
            location.hash = matches[0].id
            setSearch(false)
          }
        }} />
      <nav className="mt-3 max-h-[52vh] overflow-auto">
        {matches.map(p => <a className="block rounded-md p-2 text-sm hover:bg-accent" key={p.id} href={'#' + p.id} onClick={() => setSearch(false)}>
          {p.title}<span className="mt-1 block text-xs text-muted-foreground">{p.group} · {p.components}</span></a>)}
        {!matches.length && <p className="p-3 text-sm">未找到相关组件</p>}
      </nav>
    </EDialog>
    <div className="mx-auto flex max-w-[1440px] px-4 lg:px-8">
      <aside className="sticky top-15 hidden h-[calc(100vh-3.75rem)] w-56 shrink-0 overflow-y-auto border-r py-7 pr-5 md:block">
        <a className="mb-5 block rounded-md border px-3 py-2 text-sm font-medium hover:bg-accent" href="#admin">后台完整示例 ↗</a>
        {pages.map((p, i) => <div key={p.id}>
          {pages[i - 1]?.group !== p.group && <h2 className="mb-2 px-3 text-xs font-medium text-muted-foreground" style={{marginTop: i ? '1.5rem' : 0}}>{p.group}</h2>}
          <a className="block rounded-md px-3 py-2 text-sm hover:bg-accent aria-[current=page]:bg-muted aria-[current=page]:font-medium"
             href={'#' + p.id} aria-current={page === p ? 'page' : undefined}>{p.title}</a>
        </div>)}
      </aside>
      <main className="mx-auto min-w-0 max-w-5xl flex-1 py-8 md:px-8 lg:px-12 lg:py-12">
        <div className="flex items-center gap-2 text-sm text-muted-foreground">{page.group}<ChevronRight className="size-3"/>{page.title}</div>
        <h1 className="mt-5 text-3xl font-semibold tracking-tight">{page.title}</h1>
        <p className="mt-3 mb-5 text-base leading-7 text-muted-foreground">{page.description}</p>
        <EExample key={page.id} page={page}/>
        {page.id === 'studio' && <section className="mt-9 space-y-4">
          <h2 className="text-lg font-semibold">用于新网站</h2>
          <p className="text-sm leading-6 text-muted-foreground">
            当前使用本地安装包。在共享库根目录构建并打包，再把生成的 tgz 复制到已配置 Tailwind CSS 4 的 React 19 新站根目录。
          </p>
          <ECodeBlock language="共享库" code={'pnpm --dir foundations/web/eui-react build\npnpm --dir foundations/web/eui-react pack'}/>
          <ECodeBlock language="新站" code="pnpm add ./dwydev-eui-react-0.1.0.tgz"/>
          <p className="text-sm leading-6 text-muted-foreground">点击「复制完整 App.tsx」，粘贴到新站入口组件。代码包含主题与 EConfigProvider，收藏仅保留至页面卸载。</p>
        </section>}
        <section className="mt-9">
          <h2 className="text-lg font-semibold">本页使用</h2>
          {page.group === 'shadcn/ui 基础封装' && <p className="mt-2 text-sm text-muted-foreground">底层使用 shadcn/ui 官方组件，示例通过 EUI React 接口调用。</p>}
          {page.group === 'EUI 组合与扩展' && <p className="mt-2 text-sm text-muted-foreground">EUI 提供的通用组合、配置或扩展功能。</p>}
          {page.group.startsWith('业务组件') && <p className="mt-2 text-sm text-muted-foreground">EUI 业务封装，按需从独立模块引入。</p>}
          <div className="mt-3 flex flex-wrap gap-1.5">{page.components.split(' ').map(name => <code key={name} className="rounded-md bg-muted px-2 py-1 text-xs">{name}</code>)}</div>
        </section>
        <nav className="mt-10 flex justify-between border-t pt-5 text-sm">
          {index > 0 && <a className="flex items-center gap-2 hover:underline" href={'#' + pages[index-1].id}><ArrowLeft className="size-4"/>{pages[index-1].title}</a>}
          {pages[index+1] && <a className="ml-auto flex items-center gap-2 hover:underline" href={'#' + pages[index+1].id}>{pages[index+1].title}<ArrowRight className="size-4"/></a>}
        </nav>
      </main>
    </div>
  </>
}

createRoot(document.getElementById('root')!).render(<StrictMode><EConfigProvider><EPlayground /></EConfigProvider></StrictMode>)
