import { useState } from 'react'
import { EToggleGroup } from '@dwydev/eui-react'

export default function EToggleGroupDemo() {
  const [fit, setFit] = useState('fit')
  return <EToggleGroup value={fit} onChange={setFit} options={[{label:'适应', value:'fit'}, {label:'填充', value:'fill'}]}/>
}
