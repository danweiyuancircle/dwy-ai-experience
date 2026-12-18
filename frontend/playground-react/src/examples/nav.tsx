import { ENavigationMenu } from '@dwydev/eui-react'

export default function ENavDemo() {
  return <ENavigationMenu items={[
    {label:'画廊', href:'#studio'},
    {label:'了解更多',children:[
      {label:'作品详情',href:'#details'},
      {label:'创作流程',href:'#timeline'}
    ]}
  ]}/>
}
