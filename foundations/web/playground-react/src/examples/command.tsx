import { useState } from 'react'
import { ECommand, EKbd } from '@dwydev/eui-react'

export default function ECommandDemo() {
  const [action, setAction] = useState('未选择')
  return <div className="w-full max-w-sm space-y-4">
    <ECommand placeholder="搜索创作工具…" items={['绘图','校色','裁剪'].map(label =>
      ({label, onSelect:() => setAction(label)}))}/>
    <div className="text-sm text-muted-foreground"><EKbd>Enter</EKbd> 选择工具 · {action}</div>
  </div>
}
