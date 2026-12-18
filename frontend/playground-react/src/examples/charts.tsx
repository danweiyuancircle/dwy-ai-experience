import { useState } from 'react'
import { EButton } from '@dwydev/eui-react'
import { EChart } from '@dwydev/eui-react/charts'

export default function EChartsDemo() {
  const [bar, setBar] = useState(true)
  const data = [13, 21, 17, 38, 28, 42].map((value,i) => ({label:(i+1)+'月',value}))
  return <div className="grid w-full gap-4">
    <EChart label="月度访问量" type={bar?'bar':'line'} data={data}/>
    <EButton variant="outline" onClick={() => setBar(!bar)}>切换到{bar?'折线图':'柱状图'}</EButton>
  </div>
}
