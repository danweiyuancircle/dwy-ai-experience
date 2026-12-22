import { useState, type Key, type ReactNode } from 'react'
import { ChevronDown, ChevronLeft, ChevronRight, ChevronsLeft, ChevronsRight, Columns3, GripVertical } from 'lucide-react'
import { EButton, ECheckbox, ESelect } from '../controls'
import { ETable, type ETableProps, type ETableColumn } from '../scenes/table'
import { useSelection } from '../scenes/selection'
import { DropdownMenu, DropdownMenuCheckboxItem, DropdownMenuContent, DropdownMenuTrigger } from '../ui/dropdown-menu'

/** 支持本地全量或远程分页。排序沿用 ETable 的本页语义，允许拖动时按原始数据顺序显示。 */
export interface EPageTableProps<T> extends ETableProps<T> {
  /** 服务端接受的分页大小，须包含当前页大小。 */
  pageSizes?: readonly number[]
  defaultPageSize?: number
  /** 传入时 data 是当前页，page 从 1 开始。宿主处理翻页、排序及过滤后清空选择。 */
  pagination?: {page: number; pageSize: number; total: number; onChange: (page: number, pageSize: number) => void}
  toolbar?: ReactNode
  actions?: ReactNode
  /** 标题为文本的列参与显示设置。 */
  columnSettings?: boolean
  /** 宿主接收重排后的完整数据，需写回 data。 */
  onReorder?: (rows: T[]) => void
}

/** 组合 dashboard-01 的工具栏、列设置、跨页多选和分页，rowKey 在各页须唯一。 */
export function EPageTable<T extends object>({data, rowKey, columns, selectable, selectedRowKeys, onSelectionChange,
  defaultPageSize = 10, pageSizes, pagination, toolbar, actions, columnSettings = true, onReorder, ...table}: EPageTableProps<T>) {
  const [page, setPage] = useState(1)
  const [localSize, setSize] = useState(defaultPageSize)
  const size = pagination?.pageSize ?? localSize
  const total = pagination?.total ?? data.length
  const go = (next: number, nextSize = size) => {
    if (pagination) return pagination.onChange(next, nextSize)
    setSize(nextSize)
    setPage(next)
  }
  const [hidden, setHidden] = useState<string[]>([])
  const [selection, change] = useSelection<Key[]>({
    ...(selectedRowKeys !== undefined && {value: selectedRowKeys}), onChange: onSelectionChange,
  })
  const last = Math.max(1, Math.ceil(total / size))
  const current = pagination?.page ?? Math.min(page, last)
  const offset = (current - 1) * size
  const rows = pagination ? data : data.slice(offset, offset + size)
  const keyOf = (row: T) => typeof rowKey === 'function' ? rowKey(row) : row[rowKey] as Key
  const selected = new Set(selection)
  const checked = rows.filter(row => selected.has(keyOf(row))).length
  const visible: ETableColumn<T>[] = columns.filter(c => !hidden.includes(c.key))
    .map(c => onReorder || pagination ? {...c, sortable: false} : c)
  const settings = columns.filter(c => typeof c.title === 'string' && c.title)
  const count = settings.filter(c => !hidden.includes(c.key)).length
  if (selectable) {
    visible.unshift({
      key: '__select', className: 'w-8',
      title: <ECheckbox aria-label="全选本页" disabled={table.loading || !rows.length}
        checked={!checked ? false : checked === rows.length ? true : 'indeterminate'}
        onChange={value => {
          for (const row of rows) value ? selected.add(keyOf(row)) : selected.delete(keyOf(row))
          change([...selected])
        }}/>,
      render: (row, i) => <ECheckbox aria-label={'选择第 ' + (offset + i + 1) + ' 行'} checked={selected.has(keyOf(row))}
        onChange={value => {
          value ? selected.add(keyOf(row)) : selected.delete(keyOf(row))
          change([...selected])
        }}/>,
    })
  }
  if (onReorder && !pagination) {
    const move = (from: number, to: number) => {
      if (from === to || to < 0 || to >= rows.length) return
      const next = [...data]
      const [row] = next.splice(offset + from, 1)
      next.splice(offset + to, 0, row!)
      onReorder(next)
    }
    visible.unshift({
      key: '__move', className: 'w-8', title: <span className="sr-only">调整顺序</span>,
      render: (_, i) => <EButton aria-label={'调整第 ' + (offset + i + 1) + ' 行顺序'} title="拖动或按上下方向键调整顺序"
        variant="ghost" size="icon-sm" className="touch-none cursor-grab text-muted-foreground active:cursor-grabbing"
        onKeyDown={event => {
          if (event.key !== 'ArrowUp' && event.key !== 'ArrowDown') return
          event.preventDefault()
          move(i, i + (event.key === 'ArrowUp' ? -1 : 1))
        }}
        onPointerDown={event => {
          if (event.button === 0) event.currentTarget.setPointerCapture(event.pointerId)
        }}
        onPointerUp={event => {
          if (!event.currentTarget.hasPointerCapture(event.pointerId)) return
          const target = document.elementFromPoint(event.clientX, event.clientY)?.closest('tr')
          if (target?.parentElement === event.currentTarget.closest('tbody')) move(i, target.sectionRowIndex)
        }}><GripVertical/></EButton>,
    })
  }
  return <div className="flex min-w-0 flex-col gap-4">
    <div className="flex flex-wrap items-center justify-between gap-2">
      {toolbar}
      <div className="ml-auto flex items-center gap-2">
        {columnSettings && settings.length > 0 && <DropdownMenu>
          <DropdownMenuTrigger asChild>
            <EButton variant="outline" size="sm"><Columns3/>列设置<ChevronDown/></EButton>
          </DropdownMenuTrigger>
          <DropdownMenuContent align="end" className="w-48">
            {settings.map(c => <DropdownMenuCheckboxItem key={c.key} checked={!hidden.includes(c.key)}
              disabled={count === 1 && !hidden.includes(c.key)} onSelect={event => event.preventDefault()}
              onCheckedChange={show => setHidden(show ? hidden.filter(key => key !== c.key) : [...hidden, c.key])}>
              {c.title}
            </DropdownMenuCheckboxItem>)}
          </DropdownMenuContent>
        </DropdownMenu>}
        {actions}
      </div>
    </div>
    <ETable {...table} rowKey={rowKey} data={rows} columns={visible}
      className={'overflow-hidden rounded-lg [&_thead]:bg-muted ' + (table.className ?? '')}/>
    <div className="flex flex-wrap items-center justify-end gap-3 text-sm lg:px-4">
      <span className="mr-auto text-muted-foreground">
        {selectable && '已选 ' + (pagination ? selected.size : data.filter(row => selected.has(keyOf(row))).length) + ' / '}共 {total} 条
      </span>
      <span className="hidden sm:inline">每页行数</span>
      <ESelect aria-label="每页行数" size="sm" className="w-20" value={size}
        options={(pageSizes ?? [...new Set([size,defaultPageSize,10,20,30,40,50])].sort((a,b) => a-b)).map(value => ({value, label: String(value)}))}
        onChange={value => go(1, value)}/>
      <span>第 {current} / {last} 页</span>
      <div className="flex gap-2">
        <EButton aria-label="首页" className="hidden lg:flex" variant="outline" size="icon-sm" disabled={current === 1} onClick={() => go(1)}><ChevronsLeft/></EButton>
        <EButton aria-label="上一页" variant="outline" size="icon-sm" disabled={current === 1} onClick={() => go(current-1)}><ChevronLeft/></EButton>
        <EButton aria-label="下一页" variant="outline" size="icon-sm" disabled={current === last} onClick={() => go(current+1)}><ChevronRight/></EButton>
        <EButton aria-label="末页" className="hidden lg:flex" variant="outline" size="icon-sm" disabled={current === last} onClick={() => go(last)}><ChevronsRight/></EButton>
      </div>
    </div>
  </div>
}
