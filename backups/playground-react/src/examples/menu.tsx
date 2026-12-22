import { useState } from 'react'
import { EDropdown, EButton } from '@dwydev/eui-react'

export default function EDropdownDemo() {
  const [layout, setLayout] = useState('网格')
  return <EDropdown trigger={<EButton>{layout}</EButton>}
      items={['列表','网格'].map(label => ({label, onSelect:() => setLayout(label)}))}/>
}
