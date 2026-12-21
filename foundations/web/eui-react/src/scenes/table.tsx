import { useState, type Key, type ReactNode } from 'react'
import { ArrowDown, ArrowUp, ArrowUpDown, ChevronLeft, ChevronRight } from 'lucide-react'
import { Table, TableBody, TableCaption, TableCell, TableHead, TableHeader, TableRow } from '../ui/table'
import { Pagination, PaginationContent, PaginationEllipsis, PaginationItem } from '../ui/pagination'
import { cn } from '../cn'
import { EButton, ECheckbox } from '../controls'
import { useSelection } from './selection'

// 官方 Table 的横向滚动容器会截断 CSS sticky。保留原表头及横向滚动，
// 只在后台正文中跟随纵向滚动，表尾抵达时让出下一块内容。
function pinAdminHeader(table: HTMLTableElement|null) {
  if(!table)return
  const viewport=table.closest<HTMLElement>('[data-slot="admin-content"]')
  const header=table.tHead
  if(!viewport||!header)return
  const sync=()=>{
    const {top,height}=table.getBoundingClientRect()
    const delta=viewport.getBoundingClientRect().top-top
    const offset=Math.max(0,Math.min(delta,height-header.getBoundingClientRect().height))
    header.style.translate='0 '+offset+'px'
  }
  header.classList.add('relative','z-10','bg-background')
  const observer=new ResizeObserver(sync)
  observer.observe(table)
  observer.observe(viewport)
  viewport.addEventListener('scroll',sync,{passive:true})
  return ()=>{
    observer.disconnect()
    viewport.removeEventListener('scroll',sync)
  }
}

const compareText = new Intl.Collator(undefined, {numeric:true})

/** key 对应行字段，虚拟列或复杂数据用 render。 */
export interface ETableColumn<T> {
  key: string
  title: ReactNode
  render?: (row: T, index: number) => ReactNode
  /** 仅排序传入的行，远程分页排序由应用管理。 */
  sortable?: boolean | ((a: T, b: T) => number)
  className?: string
}

/** rowKey 必须唯一且稳定。数据的分页和获取仍由应用决定。 */
export interface ETableProps<T> {
  columns: readonly ETableColumn<T>[]
  data: readonly T[]
  rowKey: keyof T | ((row: T) => Key)
  selectable?: boolean
  selectedRowKeys?: Key[]
  onSelectionChange?: (keys: Key[]) => void
  loading?: boolean
  emptyText?: ReactNode
  caption?: string
  className?: string
}

/** 数据表格，窄屏横向滚动，自定义渲染保留单元格语义。 */
export function ETable<T extends object>({columns, data, rowKey, selectable, selectedRowKeys, onSelectionChange, loading, emptyText = '暂无数据', caption, className}: ETableProps<T>) {
  const [sort, setSort] = useState<{key:string; descending:boolean}>()
  const [selection, change] = useSelection<Key[]>({
    ...(selectedRowKeys !== undefined && {value: selectedRowKeys}), onChange: onSelectionChange,
  })
  const selected = new Set(selection)
  const active = columns.find(column => column.key === sort?.key)
  const rows = active?.sortable ? [...data].sort((a,b) => {
    const order = typeof active.sortable === 'function' ? active.sortable(a,b)
      : compareText.compare(String(a[active.key as keyof T] ?? ''), String(b[active.key as keyof T] ?? ''))
    return sort?.descending ? -order : order
  }) : data
  return <div className={cn('w-full rounded-md border', className)}>
    <Table ref={pinAdminHeader} className="text-left" aria-busy={loading}>
      {caption && <TableCaption className="pb-3">{caption}</TableCaption>}
      <TableHeader>
        <TableRow>
          {selectable && <TableHead scope="col" className="w-10"><span className="sr-only">选择</span></TableHead>}
          {columns.map(column => {
            const current = active === column && column.sortable
            const Icon = current ? sort?.descending ? ArrowDown : ArrowUp : ArrowUpDown
            return <TableHead key={column.key} scope="col" aria-sort={current ? sort?.descending ? 'descending' : 'ascending' : undefined}
              className={column.className}>
              {column.sortable ? <EButton variant="ghost" size="sm" className="-mx-2"
                onClick={() => setSort(current && sort?.descending ? undefined : {key: column.key, descending: !!current})}>
                {column.title}<Icon/>
              </EButton> : column.title}
            </TableHead>
          })}
        </TableRow>
      </TableHeader>
      <TableBody>
        {loading || data.length === 0 ?
          <TableRow><TableCell colSpan={columns.length + (selectable ? 1 : 0)} className="h-24 text-center text-muted-foreground">
            <span role="status">{loading ? '加载中…' : emptyText}</span>
          </TableCell></TableRow> :
          rows.map((row, index) => {
            const key = typeof rowKey === 'function' ? rowKey(row) : row[rowKey] as Key
            return <TableRow key={key} data-state={selectable && selected.has(key) ? 'selected' : undefined}>
              {selectable && <TableCell className="px-3">
                <ECheckbox aria-label={`选择第 ${index+1} 行`} checked={selected.has(key)} onChange={checked => {
                  const next = new Set(selected)
                  if (checked) next.add(key)
                  else next.delete(key)
                  change([...next])
                }}/>
              </TableCell>}
              {columns.map(column => <TableCell key={column.key} className={column.className}>
                {column.render ? column.render(row, index) : String(row[column.key as keyof T] ?? '')}
              </TableCell>)}
            </TableRow>
          })}
      </TableBody>
    </Table>
  </div>
}

/** 页码从 1 开始，pageSize 为正整数。切换时仅通知应用，不修改数据。 */
export function EPagination({page, pageSize, total, onChange, disabled, className}: {
  page: number
  pageSize: number
  total: number
  onChange: (page: number) => void
  disabled?: boolean
  className?: string
}) {
  const last = Math.max(1, Math.ceil(total / pageSize))
  const pages = new Set([1, page - 1, page, page + 1, last])
  const visible = [...pages].filter(n => n >= 1 && n <= last).sort((a,b) => a - b)
  return <Pagination aria-label="分页" className={className}>
    <PaginationContent className="flex-wrap">
      <PaginationItem>
        <EButton aria-label="上一页" variant="ghost" size="icon-sm" disabled={disabled || page <= 1} onClick={() => onChange(page - 1)}><ChevronLeft/></EButton>
      </PaginationItem>
      {visible.map((n, index) => <PaginationItem className="inline-flex items-center gap-1" key={n}>
        {index > 0 && n - visible[index - 1]! > 1 && <PaginationEllipsis/>}
        <EButton variant={page === n ? 'outline' : 'ghost'} size="icon-sm" aria-current={page === n ? 'page' : undefined}
          disabled={disabled} onClick={() => { if (page !== n) onChange(n) }}>{n}</EButton>
      </PaginationItem>)}
      <PaginationItem>
        <EButton aria-label="下一页" variant="ghost" size="icon-sm" disabled={disabled || page >= last} onClick={() => onChange(page + 1)}><ChevronRight/></EButton>
      </PaginationItem>
    </PaginationContent>
  </Pagination>
}
