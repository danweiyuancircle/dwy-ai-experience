import { ECascader } from '@dwydev/eui-react'

export default function ECascaderDemo() {
  const items = [
    {value:'prints', label:'版画', children:[
      {value:'coast',label:'潮汐'}, {value:'forest',label:'林间'}
    ]},
    {value:'books',label:'画册'}
  ]
  return <ECascader items={items}/>
}
