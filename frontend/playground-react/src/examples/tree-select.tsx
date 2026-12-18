import { useState } from 'react'
import { ETreeSelect } from '@dwydev/eui-react'

export default function ETreeSelectDemo() {
  const [value, setValue] = useState('coast')
  const items = [
    {value:'prints', label:'版画', children:[
      {value:'coast',label:'潮汐'}, {value:'forest',label:'林间'}
    ]},
    {value:'books',label:'画册'}
  ]
  return <ETreeSelect items={items} value={value} onChange={setValue}/>
}
