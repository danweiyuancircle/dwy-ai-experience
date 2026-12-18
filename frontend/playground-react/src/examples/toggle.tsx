import { useState } from 'react'
import { EToggle } from '@dwydev/eui-react'

export default function EToggleDemo() {
  const [pressed, setPressed] = useState(false)
  return <EToggle pressed={pressed} onChange={setPressed}>加粗</EToggle>
}
