import { Bar, BarChart, CartesianGrid, Line, LineChart, XAxis, YAxis } from 'recharts'
import { ChartContainer, ChartTooltip, ChartTooltipContent } from './ui/chart'

/** 单序列折线或柱状图。数值支持负数，读屏按原始数据播报。 */
export function EChart({ label, data, type = 'bar' }: {
  label: string
  data: readonly { label: string; value: number }[]
  type?: 'bar' | 'line'
}) {
  if (!data.length) return <p role="status">{label} · 暂无数据</p>
  const Chart = type === 'bar' ? BarChart : LineChart
  return <figure aria-label={label}>
    <figcaption className="sr-only">{label}</figcaption>
    <ChartContainer config={{ value: { label, color: 'var(--chart-1)' } }} className="w-full">
      <Chart data={data} accessibilityLayer>
        <CartesianGrid vertical={false}/>
        <XAxis dataKey="label" tickLine={false} axisLine={false} tickMargin={8}/>
        <YAxis tickLine={false} axisLine={false}/>
        <ChartTooltip content={<ChartTooltipContent/>}/>
        {type === 'bar'
          ? <Bar dataKey="value" fill="var(--color-value)" radius={4}/>
          : <Line dataKey="value" stroke="var(--color-value)" strokeWidth={2}/>}
      </Chart>
    </ChartContainer>
    <ul className="sr-only">{data.map((d,i) => <li key={i}>{d.label} {d.value}</li>)}</ul>
  </figure>
}
