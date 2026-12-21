import { useState } from 'react'
import { EFileTree } from '@dwydev/eui-react'

export default function EFileTreeDemo() {
  const [value, setValue] = useState('coast')
  const items = [
    {value:'prints', label:'版画', children:[
      {value:'coast',label:'潮汐'}, {value:'forest',label:'林间'}
    ]},
    {value:'books',label:'画册'}
  ]
  return <EFileTree items={items} value={value} onChange={setValue}/>
}
