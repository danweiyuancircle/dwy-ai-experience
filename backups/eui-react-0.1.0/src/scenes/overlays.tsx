import type { ReactElement, ReactNode } from 'react'
import { ContextMenu, ContextMenuTrigger, ContextMenuContent, ContextMenuItem } from '../ui/context-menu'
import { DropdownMenu, DropdownMenuTrigger, DropdownMenuContent, DropdownMenuItem } from '../ui/dropdown-menu'
import { Menubar, MenubarMenu, MenubarTrigger, MenubarContent, MenubarItem } from '../ui/menubar'
import { Popover, PopoverTrigger, PopoverContent } from '../ui/popover'
import { HoverCard, HoverCardTrigger, HoverCardContent } from '../ui/hover-card'
import { Tooltip, TooltipTrigger, TooltipContent } from '../ui/tooltip'
import { Command, CommandInput, CommandList, CommandEmpty, CommandItem, CommandShortcut } from '../ui/command'
import { cn } from '../cn'

/** 触发元素需要透传 ref 和事件，内容可组合表单。 */
export function EPopover({ trigger, children, align = 'center', className, ...state }: {
  trigger: ReactElement
  children: ReactNode
  align?: 'start' | 'center' | 'end'
  className?: string
  open?: boolean
  onOpenChange?: (open: boolean) => void
}) {
  return <Popover {...state}>
    <PopoverTrigger asChild>{trigger}</PopoverTrigger>
    <PopoverContent align={align} className={cn('max-w-[calc(100vw-2rem)]', className)}>
    {children}
  </PopoverContent>
  </Popover>
}

/** 仅作补充提示，子元素应支持键盘焦点并有自己的可访问名称。 */
export function ETooltip({ children, content, side = 'top', delayDuration = 300 }: {
  children: ReactElement
  content: ReactNode
  side?: 'top' | 'bottom' | 'left' | 'right'
  delayDuration?: number
}) {
  return <Tooltip delayDuration={delayDuration}>
    <TooltipTrigger asChild>{children}</TooltipTrigger>
    <TooltipContent side={side} className="max-w-xs">{content}</TooltipContent>
  </Tooltip>
}

/** 菜单项，destructive 只强调风险，二次确认由应用决定。 */
export interface EDropdownItem {
  label: ReactNode
  onSelect: () => void
  disabled?: boolean
  destructive?: boolean
  icon?: ReactNode
  shortcut?: string
}

type MenuProps = {
  trigger: ReactElement
  items: readonly EDropdownItem[]
}

function MenuItems({items, Item}: Pick<MenuProps, 'items'> & {
  Item: typeof DropdownMenuItem | typeof MenubarItem | typeof ContextMenuItem
}) {
  return items.map(({label, disabled, onSelect, destructive, icon, shortcut}, index) =>
    <Item key={index} disabled={disabled} onSelect={() => onSelect()}
      className={cn(destructive && 'text-destructive focus:bg-destructive/10 focus:text-destructive')}>
      {icon}{label}
      {shortcut && <span className="ml-auto pl-4 text-xs tracking-widest text-muted-foreground">{shortcut}</span>}
    </Item>)
}

/** 配置式操作菜单，选择后回到触发器。 */
export function EDropdown({trigger, items, align = 'end', side}: MenuProps & {
  /** 侧栏可向右展开，空间不足时由官方菜单自动避让。 */
  side?: 'top'|'bottom'|'left'|'right'
  align?: 'start' | 'center' | 'end'
}) {
  return <DropdownMenu>
    <DropdownMenuTrigger asChild>{trigger}</DropdownMenuTrigger>
    <DropdownMenuContent side={side} align={align} sideOffset={4} className="min-w-36">
      <MenuItems items={items} Item={DropdownMenuItem}/>
    </DropdownMenuContent>
  </DropdownMenu>
}

/** 右键或长按触发，trigger 应支持键盘聚焦。 */
export function EContextMenu({trigger, items}: MenuProps) {
  return <ContextMenu>
    <ContextMenuTrigger asChild>{trigger}</ContextMenuTrigger>
    <ContextMenuContent className="min-w-36">
      <MenuItems items={items} Item={ContextMenuItem}/>
    </ContextMenuContent>
  </ContextMenu>
}

/** 横向菜单栏，同组名称唯一，方向键切换。 */
export function EMenubar({menus}: {menus: readonly {label:string; items:readonly EDropdownItem[]}[]}) {
  return <Menubar className="max-w-full overflow-x-auto">
    {menus.map(({label,items}) => <MenubarMenu key={label}>
      <MenubarTrigger>
        {label}
      </MenubarTrigger>
        <MenubarContent align="start" sideOffset={4} className="min-w-36">
          <MenuItems items={items} Item={MenubarItem}/>
        </MenubarContent>
    </MenubarMenu>)}
  </Menubar>
}

/** 链接预览卡片，必读信息应保留在触发器或链接目标内。 */
export function EHoverCard({trigger, children}: {trigger: ReactElement; children: ReactNode}) {
  return <HoverCard openDelay={250}>
    <HoverCardTrigger asChild>{trigger}</HoverCardTrigger>
    <HoverCardContent className="max-w-[calc(100vw-2rem)]">
      {children}
    </HoverCardContent>
  </HoverCard>
}

/** 命令搜索面板，label 为唯一搜索词，shortcut 只展示快捷键。 */
export function ECommand({items, placeholder = '搜索命令…', emptyText = '没有匹配的命令'}: {
  items: readonly (EDropdownItem & {label:string})[]
  placeholder?: string
  emptyText?: string
}) {
  return <Command label={placeholder} className="rounded-lg border">
    <CommandInput placeholder={placeholder}/>
    <CommandList>
      <CommandEmpty>{emptyText}</CommandEmpty>
      {items.map(({label,disabled,onSelect,shortcut,icon,destructive}) =>
        <CommandItem key={label} value={label} onSelect={() => onSelect()} disabled={disabled}
          className={cn(destructive && 'text-destructive')}>
          {icon}{label}{shortcut && <CommandShortcut>{shortcut}</CommandShortcut>}
        </CommandItem>)}
    </CommandList>
  </Command>
}
