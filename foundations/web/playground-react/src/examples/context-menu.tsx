import { useState } from 'react'
import { EContextMenu } from '@dwydev/eui-react'

export default function EContextMenuDemo() {
  const [zoom, setZoom] = useState(100)
  const items = [
    {label:'放大', onSelect:() => setZoom(zoom+10), disabled:zoom >= 150},
    {label:'缩小', onSelect:() => setZoom(zoom-10), disabled:zoom <= 50},
    {label:'恢复原始尺寸', onSelect:() => setZoom(100)}
  ]
  return <EContextMenu items={items} trigger={
      <div tabIndex={0} className="grid h-36 place-items-center rounded-lg border border-dashed">
        <span style={{fontSize:zoom+'%'}}>右键调整缩放 · {zoom}%</span>
      </div>
    }/>
}
