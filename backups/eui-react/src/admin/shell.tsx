// Adapted from shadcn/ui dashboard-01 and sidebar-07 (MIT). Keep routing and actions in the host.
import { useEffect, useLayoutEffect, useRef, useState, type CSSProperties, type ReactNode } from 'react'
import { ChevronRight } from 'lucide-react'
import { Collapsible, CollapsibleContent, CollapsibleTrigger } from '../ui/collapsible'
import { ESeparator } from '../controls'
import {
  Sidebar, SidebarContent, SidebarFooter, SidebarGroup, SidebarGroupContent, SidebarGroupLabel,
  SidebarHeader, SidebarInset, SidebarMenu, SidebarMenuButton, SidebarMenuItem, SidebarProvider,
  SidebarTrigger, SidebarRail, SidebarMenuSub, SidebarMenuSubButton, SidebarMenuSubItem, useSidebar,
} from '../ui/sidebar'

/** 使用真实链接保留浏览器导航，当前项由宿主路由决定。 */
export interface EAdminMenuItem {
  key: string
  label: string
  href: string
  icon?: ReactNode
}

/** 每页使用同一层布局。工具区和账户操作由站点注入。 */
export interface EAdminShellProps {
  /** 默认 dashboard-01 保留内嵌布局。sidebar-07 折叠后保留图标。 */
  layout?: 'dashboard-01' | 'sidebar-07'
  /** 受控时由宿主持久化桌面开关，手机抽屉仍由 SidebarProvider 管理。 */
  open?: boolean
  onOpenChange?: (open:boolean)=>void
  brand: ReactNode
  title: ReactNode
  activeKey: string
  /** 默认随菜单项回到内容顶部。详情页共用菜单时传入当前路由。 */
  scrollKey?: string
  groups: readonly {label?: string; items: readonly (EAdminMenuItem | MenuBranch)[]; bottom?: boolean}[]
  quickActions?: ReactNode
  footer?: ReactNode
  actions?: ReactNode
  children: ReactNode
}

type MenuBranch = Omit<EAdminMenuItem,'href'> & {children: readonly EAdminMenuItem[]}

function Branch({item,activeKey}:{item:MenuBranch;activeKey:string}){
  const {open,setOpen,isMobile,setOpenMobile}=useSidebar()
  const active=item.children.some(child=>child.key===activeKey)
  const [expanded,expand]=useState(active)
  // 浏览器回退或业务页直达子项也需要展开所属分组。
  useEffect(()=>{if(active)expand(true)},[active,activeKey])
  return <Collapsible asChild open={expanded} onOpenChange={next=>{
    // 图标模式下子链接被官方样式隐藏，首次点击必须同时展开侧栏。
    if(!isMobile&&!open){setOpen(true);expand(true);return}
    expand(next)
  }} className="group/collapsible">
    <SidebarMenuItem>
      <CollapsibleTrigger asChild>
        <SidebarMenuButton tooltip={item.label} isActive={active&&(!expanded||(!open&&!isMobile))}>
          {item.icon}<span>{item.label}</span>
          <ChevronRight className="ml-auto transition-transform duration-200 group-data-[state=open]/collapsible:rotate-90"/>
        </SidebarMenuButton>
      </CollapsibleTrigger>
      <CollapsibleContent>
        <SidebarMenuSub>{item.children.map(child=><SidebarMenuSubItem key={child.key}>
          <SidebarMenuSubButton asChild isActive={child.key===activeKey}>
            <a href={child.href} aria-current={child.key===activeKey?'page':undefined} onClick={()=>setOpenMobile(false)}>
              {child.icon}<span>{child.label}</span>
            </a>
          </SidebarMenuSubButton>
        </SidebarMenuSubItem>)}</SidebarMenuSub>
      </CollapsibleContent>
    </SidebarMenuItem>
  </Collapsible>
}

function Navigation({brand, groups, activeKey, quickActions, footer,layout}: EAdminShellProps) {
  const icons=layout==='sidebar-07'
  const {setOpenMobile} = useSidebar()
  return <Sidebar collapsible={icons?'icon':'offcanvas'} variant={icons?'sidebar':'inset'}>
    <SidebarHeader>
      {icons?brand:<div className="flex h-8 items-center gap-2 px-1.5 text-base font-semibold">{brand}</div>}
    </SidebarHeader>
    <SidebarContent className={icons?"overscroll-contain group-data-[collapsible=icon]:overflow-y-auto":"overscroll-contain"}>
      {groups.map(({label, items, bottom}, index) =>
        <SidebarGroup key={label ?? index} className={bottom ? 'mt-auto' : undefined}>
          {label && <SidebarGroupLabel>{label}</SidebarGroupLabel>}
          <SidebarGroupContent className="flex flex-col gap-2">
            {index === 0 && quickActions && <div className="flex items-center gap-2" onClick={() => setOpenMobile(false)}>{quickActions}</div>}
            <SidebarMenu>
              {items.map(item => "children" in item ? <Branch key={item.key} item={item} activeKey={activeKey}/> : <SidebarMenuItem key={item.key}>
                <SidebarMenuButton asChild tooltip={icons?item.label:undefined} isActive={activeKey === item.key}>
                  <a href={item.href} aria-current={activeKey === item.key ? 'page' : undefined}
                    onClick={() => setOpenMobile(false)}>{item.icon}<span>{item.label}</span></a>
                </SidebarMenuButton>
              </SidebarMenuItem>)}
            </SidebarMenu>
          </SidebarGroupContent>
        </SidebarGroup>)}
    </SidebarContent>
    {footer && <SidebarFooter>{footer}</SidebarFooter>}
    {icons&&<SidebarRail aria-label="切换侧栏" title="切换侧栏"/>}
  </Sidebar>
}

/** 复用官方侧栏布局，窄屏抽屉及快捷键由 SidebarProvider 管理。 */
export function EAdminShell(props: EAdminShellProps) {
  const icons=props.layout==='sidebar-07'
  const content=useRef<HTMLDivElement>(null)
  const scrollKey=props.scrollKey??props.activeKey
  useLayoutEffect(()=>{
    const node=content.current!
    node.scrollTop=0
    node.scrollLeft=0
  },[scrollKey])
  return <SidebarProvider className="h-dvh min-h-0 overflow-hidden" open={props.open} onOpenChange={props.onOpenChange} style={icons?undefined:{
    '--sidebar-width': 'calc(var(--spacing) * 72)',
    '--header-height': 'calc(var(--spacing) * 12)',
  } as CSSProperties}>
    <Navigation {...props}/>
    <SidebarInset className="min-h-0 min-w-0 overflow-hidden">
      <header className={icons?'flex h-16 shrink-0 items-center gap-2 transition-[width,height] ease-linear group-has-data-[collapsible=icon]/sidebar-wrapper:h-12':'flex h-(--header-height) shrink-0 items-center border-b'}>
        <div className={icons?'flex w-full min-w-0 items-center gap-2 px-4':'flex w-full items-center gap-1 px-4 lg:gap-2 lg:px-6'}>
          <SidebarTrigger aria-label="切换侧栏" className="-ml-1"/>
          <ESeparator orientation="vertical" className="mx-2 data-[orientation=vertical]:h-4"/>
          {icons?<div className="shrink-0 text-sm">{props.title}</div>:<h1 className="truncate text-base font-medium">{props.title}</h1>}
          <div className="ml-auto flex min-w-0 items-center gap-2">{props.actions}</div>
        </div>
      </header>
      <div ref={content} data-slot="admin-content" className="min-h-0 min-w-0 flex-1 overflow-auto overscroll-contain">
        <div className="@container/main flex min-h-full flex-col gap-2">
          <div className={icons?'flex min-w-0 flex-col gap-4 pb-4':'flex flex-col gap-4 py-4 md:gap-6 md:py-6'}>{props.children}</div>
        </div>
      </div>
    </SidebarInset>
  </SidebarProvider>
}

/** 普通管理页的页头、说明及操作区。全宽仪表盘可直接放进 EAdminShell。 */
export function EAdminPage({title, description, actions, children}: {
  title: ReactNode
  description?: ReactNode
  actions?: ReactNode
  children: ReactNode
}) {
  return <section className="grid min-w-0 gap-4 px-4 lg:gap-6 lg:px-6">
    <div className="flex flex-wrap items-center justify-between gap-3">
      <div>
        <h2 className="text-2xl font-semibold tracking-tight">{title}</h2>
        {description && <p className="mt-1 text-sm text-muted-foreground">{description}</p>}
      </div>
      {actions}
    </div>
    {children}
  </section>
}
