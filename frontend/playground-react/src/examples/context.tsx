import { useState } from 'react'
import { EMenubar } from '@dwydev/eui-react'

export default function EMenubarDemo() {
  const [zoom, setZoom] = useState(100)
  const items = [
    {label:'放大', onSelect:() => setZoom(zoom+10), disabled:zoom >= 150},
    {label:'缩小', onSelect:() => setZoom(zoom-10), disabled:zoom <= 50},
    {label:'恢复原始尺寸', onSelect:() => setZoom(100)}
  ]
  return <div className="grid gap-3"><EMenubar menus={[{label:'视图',items}]}/>{zoom}%</div>
}
