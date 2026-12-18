// 基于 shadcn/ui new-york-v4 dashboard-01 的 SectionCards 和 ChartAreaInteractive。
import { useEffect, useId, useState, type ReactNode } from 'react'
import { TrendingDown, TrendingUp } from 'lucide-react'
import { Area, AreaChart, CartesianGrid, XAxis } from 'recharts'
import { EBadge, EEmpty, ESelect, EToggleGroup } from '../controls'
import { useIsMobile } from '../hooks/use-mobile'
import { Card, CardAction, CardContent, CardDescription, CardFooter, CardHeader, CardTitle } from '../ui/card'
import { ChartContainer, ChartTooltip, ChartTooltipContent } from '../ui/chart'

/** 指标值由调用方格式化。change 为百分数，传入 12.5 展示 +12.5%。 */
export function EStatCard({ label, value, change, summary, description }: {
  label: string
  value: ReactNode
  change?: number
  summary?: ReactNode
  description?: ReactNode
}) {
  const Trend = change ? change > 0 ? TrendingUp : TrendingDown : null
  return <Card className="@container/card bg-gradient-to-t from-primary/5 to-card shadow-xs dark:bg-card">
    <CardHeader>
      <CardDescription>{label}</CardDescription>
      <CardTitle className="text-2xl font-semibold tabular-nums @[250px]/card:text-3xl">{value}</CardTitle>
      {change !== undefined && <CardAction>
        <EBadge variant="outline">{Trend && <Trend/>}{change > 0 && '+'}{change}%</EBadge>
      </CardAction>}
    </CardHeader>
    {(summary != null || description != null) && <CardFooter className="flex-col items-start gap-1.5 text-sm">
      {summary != null && <div className="flex gap-2 items-center font-medium">{summary}{Trend && <Trend className="size-4"/>}</div>}
      {description != null && <div className="text-muted-foreground">{description}</div>}
    </CardFooter>}
  </Card>
}

const ranges = [
  { value: '90', label: '近 90 天' },
  { value: '30', label: '近 30 天' },
  { value: '7', label: '近 7 天' },
]
const dates = new Intl.DateTimeFormat('zh-CN', { month: 'short', day: 'numeric', timeZone: 'UTC' })
const formatDay = (date: string) => dates.format(new Date(date))

/** 两组每日数据，按 YYYY-MM-DD 升序传入。以末日为区间终点，缺失的日期不补零。 */
export function EAreaChart({ title, data, labels = ['桌面端', '移动端'], stacked = true }: {
  title: string
  data: readonly { date: string; desktop: number; mobile: number }[]
  /** 两个数值不可相加时传 false。 */
  stacked?: boolean
  labels?: readonly [string, string]
}) {
  const id = useId()
  const mobile = useIsMobile()
  const [range, setRange] = useState('90')
  useEffect(() => {
    if (mobile) setRange('7')
  }, [mobile])
  const last = data.at(-1)
  const end = last && Date.parse(last.date)
  const visible = end === undefined ? [] : data.filter(row => end - Date.parse(row.date) < Number(range) * 86400000)
  const config = {
    desktop: { label: labels[0], color: 'var(--primary)' },
    mobile: { label: labels[1], color: 'var(--primary)' },
  }
  return <Card className="@container/card">
    <CardHeader>
      <CardTitle>{title}</CardTitle>
      <CardDescription>近 {range} 天</CardDescription>
      <CardAction>
        <EToggleGroup aria-label="统计区间" options={ranges} value={range} onChange={value => value && setRange(value)}
          variant="outline" className="*:data-[slot=toggle-group-item]:!px-4 @max-[767px]/card:hidden!"/>
        <ESelect aria-label="统计区间" options={ranges} value={range} onChange={setRange}
          className="w-28 @[767px]/card:hidden!" size="sm"/>
      </CardAction>
    </CardHeader>
    <CardContent className="px-2 pt-4 sm:px-6 sm:pt-6">
      {!visible.length ? <EEmpty title="暂无数据"/> : <>
        <ChartContainer config={config} className="aspect-auto h-[250px] w-full">
          <AreaChart data={visible}>
            <defs>
              {['desktop', 'mobile'].map(key => <linearGradient key={key} id={id + key} x1="0" y1="0" x2="0" y2="1">
                <stop offset="5%" stopColor={`var(--color-${key})`} stopOpacity={key === 'desktop' ? 1 : 0.8}/>
                <stop offset="95%" stopColor={`var(--color-${key})`} stopOpacity={0.1}/>
              </linearGradient>)}
            </defs>
            <CartesianGrid vertical={false}/>
            <XAxis dataKey="date" tickLine={false} axisLine={false} tickMargin={8} minTickGap={32} tickFormatter={formatDay}/>
            <ChartTooltip cursor={false} content={<ChartTooltipContent
              labelFormatter={value => typeof value === 'string' ? formatDay(value) : value} indicator="dot"/>}/>
            {['mobile', 'desktop'].map(key => <Area key={key} dataKey={key} type="natural" stackId={stacked ? "a" : undefined}
              fill={`url(#${id + key})`} stroke={`var(--color-${key})`}/>)}
          </AreaChart>
        </ChartContainer>
        <table className="sr-only" aria-label={title}>
          <thead><tr><th>日期</th><th>{labels[0]}</th><th>{labels[1]}</th></tr></thead>
          <tbody>{visible.map(row => <tr key={row.date}><th>{row.date}</th><td>{row.desktop}</td><td>{row.mobile}</td></tr>)}</tbody>
        </table>
      </>}
    </CardContent>
  </Card>
}
