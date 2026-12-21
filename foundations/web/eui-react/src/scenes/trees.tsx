import { useState } from 'react'
import { ArrowLeft, ArrowRight, ChevronRight, ChevronsUpDown, File, Folder, FolderOpen } from 'lucide-react'
import { EButton, ECheckbox, ESelect } from '../controls'
import { Collapsible, CollapsibleContent, CollapsibleTrigger } from '../ui/collapsible'
import { EPopover } from './overlays'
import { useSelection, type Selection } from './selection'

/** 节点值在整棵树内唯一。有 children 的文件节点表示目录。 */
export interface ETreeItem {
  label: string
  value: string
  children?: readonly ETreeItem[]
  disabled?: boolean
}

/** 默认折叠，传 defaultExpanded 指定初始展开的节点值。 */
export interface ETreeProps extends Selection<string> {
  items: readonly ETreeItem[]
  defaultExpanded?: readonly string[]
}

function pathTo(items: readonly ETreeItem[], value: string): ETreeItem[] {
  for (const item of items) {
    if (item.value === value) return [item]
    if (!item.children) continue
    const path = pathTo(item.children, value)
    if (path.length) return [item, ...path]
  }
  return []
}

function TreeList(props: ETreeProps & {files?: boolean}) {
  const [value, select] = useSelection(props)
  const [expanded, setExpanded] = useState(() =>
    new Set(props.defaultExpanded ?? (value === undefined ? [] : pathTo(props.items, value).slice(0, -1).map(item => item.value))))
  function branch(items: readonly ETreeItem[]) {
    return <ul className="space-y-0.5">
      {items.map(item => {
        const open = expanded.has(item.value)
        const icon = item.children ? open ? <FolderOpen/> : <Folder/> : <File/>
        return <Collapsible key={item.value} asChild open={open} onOpenChange={shown => {
          const next = new Set(expanded)
          if (shown) next.add(item.value)
          else next.delete(item.value)
          setExpanded(next)
        }}>
          <li>
            <div className="flex items-center">
              {item.children?.length ?
                <CollapsibleTrigger asChild>
                  <EButton variant="ghost" size="icon-sm" aria-label={(open ? '折叠' : '展开') + item.label}>
                    <ChevronRight className={open ? 'rotate-90' : ''}/>
                  </EButton>
                </CollapsibleTrigger>
                : <span className="size-8 shrink-0"/>}
              <EButton size="sm" className="min-w-0 flex-1 justify-start" disabled={item.disabled}
                aria-pressed={item.value === value} variant={item.value === value ? 'secondary' : 'ghost'}
                onClick={() => select(item.value)}>
                {props.files && icon}<span className="truncate">{item.label}</span>
              </EButton>
            </div>
            {item.children && <CollapsibleContent className="ml-4 border-l pl-1">
              {open && branch(item.children)}
            </CollapsibleContent>}
          </li>
        </Collapsible>
      })}
    </ul>
  }
  return branch(props.items)
}

/** 递归节点列表，展开和选中互不影响。 */
export function ETree(props: ETreeProps) {
  return <TreeList {...props}/>
}

/** 用文件及文件夹图标展示应用提供的层级数据，不访问设备文件。 */
export function EFileTree(props: ETreeProps) {
  return <TreeList {...props} files/>
}

/** 选择后收起，重新打开时展开已选节点的父级。 */
export function ETreeSelect(props: ETreeProps & {placeholder?: string}) {
  const [open, setOpen] = useState(false)
  const [value, change] = useSelection(props)
  const current = value === undefined ? undefined : pathTo(props.items, value).at(-1)
  return <EPopover open={open} onOpenChange={setOpen} align="start" className="max-h-72 p-1"
    trigger={<EButton variant="outline" className="w-full justify-between">{current?.label ?? props.placeholder ?? '请选择'}<ChevronsUpDown/></EButton>}>
    <ETree items={props.items} defaultExpanded={props.defaultExpanded} value={value} onChange={next => { change(next); setOpen(false) }}/>
  </EPopover>
}

/** 每级选择均返回当前路径，变更父节点自动移除其后的选择。 */
export function ECascader(props: Selection<string[]> & {items: readonly ETreeItem[]}) {
  const [path, change] = useSelection(props)
  const controls = []
  let items: readonly ETreeItem[] | undefined = props.items
  while (items?.length) {
    const depth = controls.length
    const selected: ETreeItem | undefined = items.find(item => item.value === path?.[depth])
    controls.push(<ESelect key={depth} aria-label={'第 ' + (depth + 1) + ' 级'} value={selected?.value}
      options={items} onChange={next => change([...(path?.slice(0, depth) ?? []), next])}/>)
    items = selected?.children
  }
  return <div className="grid gap-2 sm:flex">{controls}</div>
}

/** 穿梭框，value 表示已选值。选项值必须唯一，禁用项不能移动。 */
export function ETransfer(props: Selection<string[]> & {options: readonly Omit<ETreeItem, 'children'>[]}) {
  const [value, change] = useSelection(props)
  const [checked, setChecked] = useState<string[]>([])
  const selected = new Set(value)
  const available = props.options.filter(item => !item.disabled && checked.includes(item.value))
  function panel(chosen: boolean) {
    const items = props.options.filter(item => selected.has(item.value) === chosen)
    return <fieldset className="min-w-0 flex-1 rounded-md border p-3">
      <legend className="px-1 text-sm font-medium">{chosen ? '已选' : '可选'} ({items.length})</legend>
      <div className="grid max-h-56 gap-3 overflow-auto p-1">
        {items.map(item => <ECheckbox key={item.value} disabled={item.disabled} checked={checked.includes(item.value)}
          onChange={on => setChecked(prev => on ? [...prev, item.value] : prev.filter(v => v !== item.value))}>
          {item.label}
        </ECheckbox>)}
      </div>
    </fieldset>
  }
  function move(toSelected: boolean) {
    const source = available.filter(item => selected.has(item.value) !== toSelected)
    return <EButton variant="outline" size="icon-sm" disabled={!source.length} aria-label={toSelected ? '加入已选' : '移回可选'}
      onClick={() => {
        const next = new Set(selected)
        for (const item of source) {
          if (toSelected) next.add(item.value)
          else next.delete(item.value)
        }
        change([...next])
        setChecked([])
      }}>{toSelected ? <ArrowRight/> : <ArrowLeft/>}</EButton>
  }
  return <div className="flex gap-2">
    {panel(false)}
    <div className="flex flex-col justify-center gap-2">{move(true)}{move(false)}</div>
    {panel(true)}
  </div>
}
