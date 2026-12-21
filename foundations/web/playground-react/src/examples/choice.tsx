import { useState } from 'react'
import { ECheckbox } from '@dwydev/eui-react'

export default function ECheckboxDemo() {
  const extras = ['使用环保包装', '附赠明信片']
  const [selected, setSelected] = useState([extras[0]])
  const checked = selected.length === extras.length ? true : selected.length === 0 ? false : 'indeterminate'
  return <div className="grid gap-6">
    <div className="grid gap-3">
      <ECheckbox checked={checked} onChange={all => setSelected(all ? extras : [])}>全选附加服务</ECheckbox>
      <div className="grid gap-3 pl-6">
        {extras.map(item => <ECheckbox key={item} checked={selected.includes(item)}
          onChange={active => setSelected(active ? [...selected, item] : selected.filter(name => name !== item))}>
          {item}
        </ECheckbox>)}
      </div>
    </div>
  </div>
}
