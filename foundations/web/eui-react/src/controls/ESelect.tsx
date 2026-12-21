import { useState, type ComponentProps, type ReactNode } from 'react'
import { X } from 'lucide-react'
import { cn } from '../cn'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '../ui/select'
import { Combobox, ComboboxContent, ComboboxEmpty, ComboboxInput, ComboboxItem, ComboboxList, ComboboxTrigger } from '../ui/combobox'
import { EButton, type EOption } from './inputs'
import { useRemoteOptions } from './useRemoteOptions'

type Selection<V> = {
  value?: V
  defaultValue?: V
  onChange?: (value: V) => void
}

/** 多选使用数组，单选清空返回 undefined。renderOption 只替换内容，保留键盘及选择行为。 */
export type ESelectProps<V extends string | number> = Pick<ComponentProps<'button'>,
  'name' | 'id' | 'className' | 'disabled' | 'aria-label' | 'aria-labelledby' | 'aria-invalid' | 'aria-describedby' | 'ref'> & {
  options: readonly EOption<V>[]
  /** 打开时以空串查询。初始选中项的文案由 options 提供。 */
  remoteMethod?: (query: string, signal: AbortSignal) => Promise<readonly EOption<V>[]>
  size?: ComponentProps<typeof SelectTrigger>['size']
  placeholder?: string
  filterable?: boolean
  emptyText?: string
  renderOption?: (option: EOption<V>) => ReactNode
} & (
  | ({ multiple: true; clearable?: boolean } & Selection<V[]>)
  | ({ multiple?: false; clearable: true } & Selection<V | undefined>)
  | ({ multiple?: false; clearable?: false } & Selection<V>)
)

/** 配置式下拉选择，传入 value（包括显式 undefined）时由调用方控制。 */
export function ESelect<V extends string | number>(props: ESelectProps<V>) {
  const { options, size, name, multiple, filterable, clearable, className, placeholder = '请选择',
    remoteMethod, renderOption, emptyText = '暂无选项', value, defaultValue, onChange, ...trigger } = props
  const [open, setOpen] = useState(false)
  const [query, setQuery] = useState('')
  const [picked, setPicked] = useState<readonly EOption<V>[]>([])
  const remote = useRemoteOptions(open ? query : undefined, remoteMethod)
  const visible = remoteMethod ? remote?.items ?? [] : options
  const searchable = !!remoteMethod || filterable
  function changeOpen(next: boolean) {
    setOpen(next)
    if (!next) setQuery('')
  }
  const [local, setLocal] = useState(defaultValue)
  const current = 'value' in props ? value : local
  const selected = current === undefined ? [] : Array.isArray(current) ? current : [current]
  const find = (v: V) => visible.find(item => item.value === v) ?? options.find(item => item.value === v) ?? picked.find(item => item.value === v)
  const label = (v: V) => find(v)?.label ?? String(v)
  const showClear = clearable && selected.length > 0
  const itemText = (item: EOption<V>) => renderOption ? renderOption(item) : item.label
  const change = (next: V | V[] | null) => {
    if (remoteMethod) setPicked((next == null ? [] : Array.isArray(next) ? next : [next]).map(v => find(v)!))
    if (multiple) {
      const values = Array.isArray(next) ? next : []
      setLocal(values)
      onChange?.(values)
    } else if (next == null) {
      if (!clearable) return
      setLocal(undefined)
      onChange?.(undefined)
    } else if (!Array.isArray(next)) {
      setLocal(next)
      onChange?.(next)
    }
  }
  const classes = cn('w-full min-w-0 justify-between', showClear && 'pr-10 has-[>svg]:pr-10')
  return <div className={cn('relative inline-flex min-w-0 items-center', className)}>
    {name && selected.map(v => <input key={JSON.stringify(v)} type="hidden" name={name} value={v} disabled={trigger.disabled} />)}
    {multiple || searchable ? (
      <Combobox<V, boolean> multiple={multiple} disabled={trigger.disabled} items={visible.map(item => item.value)}
        value={multiple ? selected : selected[0] ?? null} onValueChange={change} itemToStringLabel={label}
        onInputValueChange={setQuery} filter={remoteMethod ? null : undefined} open={open} onOpenChange={changeOpen}>
        <ComboboxTrigger {...trigger} render={<EButton variant="outline" size={size} />} className={cn(classes, 'font-normal')}>
          {selected.length ? <span className="truncate">{selected.map(label).join('、')}</span> : <span className="truncate text-muted-foreground">{placeholder}</span>}
        </ComboboxTrigger>
        <ComboboxContent>
          <ComboboxInput aria-label="搜索" placeholder="搜索…" showTrigger={false} />
          <ComboboxEmpty>
            {remoteMethod && !remote ? '加载中…' : remote?.error ? '加载失败，请重新搜索' : emptyText}
          </ComboboxEmpty>
          <ComboboxList>
            {(v: V) => {
              const item = find(v)!
              return <ComboboxItem key={JSON.stringify(v)} value={v} disabled={item.disabled}>{itemText(item)}</ComboboxItem>
            }}
          </ComboboxList>
        </ComboboxContent>
      </Combobox>
    ) : (
      <Select disabled={trigger.disabled} value={selected.length ? JSON.stringify(selected[0]) : ''}
        onValueChange={key => change(options.find(item => JSON.stringify(item.value) === key)?.value ?? null)}>
        <SelectTrigger {...trigger} className={classes} size={size}>
          <SelectValue placeholder={placeholder}>{selected.length ? label(selected[0]) : undefined}</SelectValue>
        </SelectTrigger>
        <SelectContent>
          {options.length === 0 && <div role="status" className="p-2 text-sm text-muted-foreground">{emptyText}</div>}
          {options.map(item => <SelectItem key={JSON.stringify(item.value)} value={JSON.stringify(item.value)} disabled={item.disabled}
            textValue={item.label}>{itemText(item)}</SelectItem>)}
        </SelectContent>
      </Select>
    )}
    {showClear && <EButton variant="ghost" size="icon-sm" className="absolute right-1 size-6"
      disabled={trigger.disabled} aria-label="清空" onClick={() => change(null)}><X /></EButton>}
  </div>
}
