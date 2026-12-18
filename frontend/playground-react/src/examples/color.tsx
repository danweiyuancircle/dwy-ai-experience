import { useState } from 'react'
import { EColorPicker } from '@dwydev/eui-react'

export default function EColorPickerDemo() {
  const [color, setColor] = useState('#2549b3')
  return <div className="grid w-full max-w-xs gap-5">
    <div className="h-28 rounded-lg" style={{backgroundColor:color}} />
    <EColorPicker aria-label="颜色" value={color} onChange={setColor}/>
  </div>
}
