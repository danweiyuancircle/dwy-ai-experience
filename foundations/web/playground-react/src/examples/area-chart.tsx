import { EAreaChart } from '@dwydev/eui-react/admin'

const data = Array.from({length: 90}, (_, day) => ({
  date: new Date(Date.UTC(2026, 0, day + 1)).toISOString().slice(0, 10),
  desktop: Math.round(160 + day + 40 * Math.sin(day / 3)),
  mobile: Math.round(70 + day / 2 + 30 * Math.cos(day / 5)),
}))

export default function EAreaChartDemo() {
  return <div className="w-full min-w-0">
    <EAreaChart title="访问量示例" labels={['因子目录', '因子分组']} data={data} />
  </div>
}
