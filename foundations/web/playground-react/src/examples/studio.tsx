// React 19 + Tailwind CSS 4。把打包得到的 tgz 放到新站根目录后执行
// pnpm add ./dwydev-eui-react-0.1.0.tgz
// 另在应用样式入口保留 @import "tailwindcss"。
import { useState } from 'react'
import { EBadge, EButton, EConfigProvider, EDialog, EEmpty, ESelect } from '@dwydev/eui-react'
import '@dwydev/eui-react/theme'
import { Bookmark, Shapes } from '@dwydev/eui-react/icons'

const prints = [
  { name: '潮汐', series: '海岸', year: 2025, paper: '#eee8d6', ink: '#2549b3', accent: '#ef6439' },
  { name: '暮色', series: '山野', year: 2026, paper: '#ed693f', ink: '#2d2523', accent: '#ffe4aa' },
  { name: '林间', series: '山野', year: 2026, paper: '#d7ddbe', ink: '#205448', accent: '#fff6d8' },
]

function EPrint({ print }: { print: typeof prints[number] }) {
  return <svg viewBox="0 0 240 284" role="img" aria-label={print.name} className="w-full rounded-md" style={{ background: print.paper }}>
    <circle cx={print.name === '暮色' ? 120 : 168} cy="83" r={print.name === '暮色' ? 63 : 38} fill={print.accent}/>
    <g fill="none" stroke={print.ink} strokeWidth="8">
      {Array.from({length: 16}, (_, i) => <path key={i} transform={`translate(0 ${i * 13})`}
        d={print.name === '潮汐' ? 'M-20 75 Q55 55 105 120 T260 120'
          : print.name === '暮色' ? 'M-20 193 L74 103 L141 161 L260 95'
          : 'M-20 195 Q86 -14 111 142 T260 74'} />)}
    </g>
  </svg>
}

/** 独立站点入口，已有 Provider 的页面可直接使用 EStudio。 */
export default function EApp() {
  return <EConfigProvider><main className="mx-auto max-w-5xl"><EStudio /></main></EConfigProvider>
}

/** 画廊预览共用站点主题，收藏仅保留至页面卸载。 */
export function EStudio() {
  const [saved, setSaved] = useState<string[]>([])
  const [onlySaved, setOnlySaved] = useState(false)
  const [series, setSeries] = useState('全部系列')
  const visible = prints.filter(item => (!onlySaved || saved.includes(item.name)) && (series === '全部系列' || item.series === series))
  return <section className="p-5 sm:p-8">
    <div className="flex items-center justify-between border-b pb-4">
      <strong className="flex items-center gap-2 font-semibold tracking-tight"><Shapes size={21}/> Folio Press</strong>
      <EButton size="sm" variant={onlySaved ? 'secondary' : 'ghost'} aria-pressed={onlySaved} onClick={() => setOnlySaved(!onlySaved)}>
        <Bookmark/> 收藏 {saved.length}
      </EButton>
    </div>
    <div className="my-6 flex flex-wrap items-center justify-between gap-3">
      <h2 className="text-2xl font-semibold tracking-tight">限量版画</h2>
      <div className="w-32"><ESelect aria-label="作品系列" value={series} onChange={setSeries}
        options={['全部系列', '海岸', '山野'].map(value => ({label:value, value}))} /></div>
    </div>
    <div className="grid gap-5 sm:grid-cols-3">
      {visible.map(item => {
        const active = saved.includes(item.name)
        return <article key={item.name}>
          <EDialog title={item.name} description={item.series + '系列 · ' + item.year + ' · 艺术微喷'}
            trigger={<button className="block w-full" aria-label={'查看' + item.name}><EPrint print={item}/></button>}>
            <div className="mx-auto w-full max-w-72"><EPrint print={item}/></div>
          </EDialog>
          <div className="mt-3 flex items-center justify-between">
            <span className="text-sm font-medium">{item.name}</span>
            <EButton aria-label={(active ? '取消收藏' : '收藏') + item.name} aria-pressed={active}
              variant="ghost" size="icon-sm"
              onClick={() => setSaved(active ? saved.filter(name => name !== item.name) : [...saved, item.name])}>
              <Bookmark fill={active ? 'currentColor' : 'none'}/>
            </EButton>
          </div>
          <div className="flex items-center gap-2 text-xs text-[var(--muted-foreground)]">
            <EBadge variant="secondary">{item.series}</EBadge>{item.year}
          </div>
        </article>
      })}
    </div>
    {!visible.length && <EEmpty title="没有符合条件的作品">
      <EButton variant="outline" onClick={() => { setSeries('全部系列'); setOnlySaved(false) }}>查看全部</EButton>
    </EEmpty>}
  </section>
}
