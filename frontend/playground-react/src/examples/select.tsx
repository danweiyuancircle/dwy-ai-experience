import { useState } from 'react'
import { ESelect } from '@dwydev/eui-react'

async function search(query: string, signal: AbortSignal) {
  signal.throwIfAborted()
  return ['海岸', '山野', '城市'].filter(name => name.includes(query))
    .map(value => ({ label: value, value }))
}

export default function ESelectDemo() {
  const [value, setValue] = useState<string[]>(['版画'])
  const options = ['版画', '摄影', '水彩', '油画', '雕塑'].map(value => ({ label: value, value }))
  return <div className="grid w-full max-w-sm gap-3">
    <ESelect aria-label="作品类型" filterable multiple clearable placeholder="选择类型"
      options={options} value={value} onChange={setValue} />
    <p className="text-sm text-muted-foreground">已选 {value.length} 项</p>
    <ESelect aria-label="作品系列" clearable placeholder="异步搜索系列" options={[]} remoteMethod={search} />
  </div>
}
