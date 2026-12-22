import { useState } from 'react'
import { EAvatar, EBadge, EButton, EDropdown, useTheme } from '@dwydev/eui-react'
import { EAdminPage, EAdminShell } from '@dwydev/eui-react/admin'
import { ChartNoAxesCombined, CirclePlus, ClipboardList, Layers, LayoutDashboard, MoreVertical, Users } from '@dwydev/eui-react/icons'
import { EOverview } from './EOverview'
import { ETasks } from './ETasks'
import Team from '../examples/page-table'
import Groups from '../examples/admin-page'

const items = [
  {key:'admin', label:'运营概览', href:'#admin', icon:<LayoutDashboard/>},
  {key:'admin/tasks', label:'运营任务', href:'#admin/tasks', icon:<ClipboardList/>},
  {key:'admin/users', label:'研究团队', href:'#admin/users', icon:<Users/>},
  {key:'admin/groups', label:'因子分组', href:'#admin/groups', icon:<Layers/>},
]

/** 静态业务示例，不读取真实用户和订单。任务编辑仅在本次演示有效。 */
export default function EAdmin({route}: {route:string}) {
  const [create, setCreate] = useState(false)
  const {setTheme} = useTheme()
  const page = items.find(item => item.key === route) ?? items[0]
  const tasks = page.key === 'admin/tasks'
  return <EAdminShell layout="sidebar-07" title={page.label} activeKey={page.key}
    brand={<div className="flex h-8 items-center gap-2 px-1.5 font-semibold"><ChartNoAxesCombined className="size-5 shrink-0"/><span className="group-data-[collapsible=icon]:hidden">AI Quanta</span></div>}
    groups={[{items:items.slice(0,2)}, {items:[{key:'research',icon:<Layers/>,label:'研究管理',children:items.slice(2)}]}]}
    quickActions={<EButton size="sm" aria-label="快速创建" className="flex-1 justify-start group-data-[collapsible=icon]:size-8 group-data-[collapsible=icon]:p-2" onClick={() => {
      location.hash = 'admin/tasks'
      setCreate(true)
    }}><CirclePlus/><span className="group-data-[collapsible=icon]:hidden">快速创建</span></EButton>}
    actions={<><EBadge variant="outline">示例数据</EBadge><EButton size="sm" variant="ghost" asChild><a href="#admin-shell">返回文档</a></EButton></>}
    footer={<EDropdown side="right" trigger={<EButton aria-label="研究员菜单" variant="ghost" className="h-12 w-full justify-start group-data-[collapsible=icon]:size-8 group-data-[collapsible=icon]:p-0">
      <EAvatar alt="研究员"/><span className="group-data-[collapsible=icon]:hidden">研究员</span><MoreVertical className="ml-auto group-data-[collapsible=icon]:hidden"/>
    </EButton>} items={[
      {label:'浅色模式',onSelect:()=>setTheme('light')},
      {label:'深色模式',onSelect:()=>setTheme('dark')},
      {label:'主题与配色',onSelect:()=>{location.hash='theme'}},
    ]}/>}>
    {page.key === 'admin' && <EOverview/>}
    <div hidden={!tasks && page.key !== 'admin'}>
      <ETasks createOpen={create} onCreateOpenChange={setCreate}/>
    </div>
    {page.key === 'admin/users' && <EAdminPage title="研究团队"><Team/></EAdminPage>}
    {page.key === 'admin/groups' && <Groups/>}
  </EAdminShell>
}
