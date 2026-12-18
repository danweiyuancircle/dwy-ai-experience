import { useState } from 'react'
import { ESlider, EProgress } from '@dwydev/eui-react'

export default function ESliderDemo() {
  const [value, setValue] = useState(65)
  const [range, setRange] = useState([80, 240])
  return <div className="grid w-full max-w-xs gap-5 text-sm">
    <span>印刷进度 {value}%</span>
    <ESlider aria-label="模拟进度" min={0} max={100} value={value} onChange={setValue} />
    <EProgress aria-label="印刷进度" value={value} />
    <span className="mt-3">价格范围 ¥{range[0]} – ¥{range[1]}</span>
    <ESlider aria-label="价格范围" min={0} max={500} step={10} minStepsBetweenThumbs={1}
      value={range} onChange={setRange}/>
  </div>
}
