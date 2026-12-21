import { ETimeline } from '@dwydev/eui-react'

export default function ETimelineDemo() {
  const items = [
    {title:'定稿', description:'确认作品和尺寸'},
    {title:'印刷', description:'校对颜色并装裱'},
    {title:'寄出', description:'登记物流信息'}
  ]
  return <ETimeline items={items}/>
}
