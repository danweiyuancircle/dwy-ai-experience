import { useEffect, useRef, useState } from 'react'
import { ChevronDown } from 'lucide-react'
import { Calendar } from '../ui/calendar'
import { zhCN } from 'react-day-picker/locale/zh-CN'
import dayjs from 'dayjs'
import { EButton } from '../controls'
import { cn } from '../cn'
import { EPopover } from './overlays'
import { type Selection, useSelection } from './selection'
import type { EPickerProps } from './files'

/** 本地日历闭区间，只选起点时 to 为空。 */
export type EDateRange = {from: Date; to?: Date}

const dateLabel = new Intl.DateTimeFormat('zh-CN', {dateStyle: 'long'})

const calendar = {
  locale: zhCN,
  labels: { labelDayButton: (day: Date) => dateLabel.format(day) },
}

/** 单日选择，方向键逐日或逐周移动，PageUp 与 PageDown 逐月移动。 */
export function ECalendar(props: Selection<Date> & {
  autoFocus?: boolean
  disabled?: (day: Date) => boolean
  className?: string
}) {
  const [value, change] = useSelection(props)
  return <Calendar {...calendar} mode="single" required defaultMonth={value} selected={value} onSelect={change}
    autoFocus={props.autoFocus} disabled={props.disabled} className={cn('rounded-lg border', props.className)}/>
}

/** 日期范围选择，第二次选择自动按本地日期排序，第三次重新起选。 */
export function ERangeCalendar(props: Selection<EDateRange>) {
  const [range, change] = useSelection(props)
  return <Calendar {...calendar} mode="range" required resetOnSelect defaultMonth={range?.from} selected={range}
    className="rounded-lg border"
    onSelect={({from, to}) => { if (from) change({from, to}) }}/>
}

function localDate(value: string | undefined) {
  if (!value) return
  const date = dayjs(value)
  if (date.format('YYYY-MM-DD') === value) return date.toDate()
}

/** 日期用本地 YYYY-MM-DD 字符串，选中后关闭，Delete 或退格键清空。 */
export function EDatePicker(props: EPickerProps) {
  const { id, className, autoFocus, disabled, readOnly, required, min, max, step, placeholder = '选择日期',
    'aria-label': label, 'aria-labelledby': labelledBy, 'aria-describedby': describedBy,
    'aria-invalid': invalid, value: controlled, defaultValue, onChange, ...input } = props
  const [local, setLocal] = useState(defaultValue)
  const value = controlled ?? local
  const [open, setOpen] = useState(false)
  const button = useRef<HTMLButtonElement>(null)
  useEffect(() => {
    const form = button.current?.form
    if (!form || controlled !== undefined) return
    const reset = () => { setLocal(defaultValue); setOpen(false) }
    form.addEventListener('reset', reset)
    return () => form.removeEventListener('reset', reset)
  }, [controlled, defaultValue, input.form])
  const selected = localDate(value)
  const start = localDate(typeof min === 'string' ? min : undefined)
  const end = localDate(typeof max === 'string' ? max : undefined)
  const base = start ?? localDate(defaultValue) ?? new Date(1970, 0, 1)
  function choose(day?: Date) {
    const next = day ? dayjs(day).format('YYYY-MM-DD') : ''
    if (controlled === undefined) setLocal(next)
    onChange?.(next)
    setOpen(false)
  }
  return <>
    <EPopover open={open} onOpenChange={setOpen} align="start" className="w-fit rounded-lg p-0"
      trigger={<EButton ref={button} id={id} form={input.form} variant="outline" disabled={disabled || readOnly} autoFocus={autoFocus}
        aria-label={label} aria-labelledby={labelledBy} aria-describedby={describedBy} aria-invalid={invalid}
        className={cn('w-[15.625rem] max-w-full justify-between font-normal', !selected && 'text-muted-foreground', className)}
        onKeyDown={event => {
          if (event.key === 'Delete' || event.key === 'Backspace') {
            event.preventDefault()
            choose()
          }
        }}>
        {selected ? dayjs(selected).format('YYYY/MM/DD') : placeholder}
        <ChevronDown aria-hidden className="opacity-60"/>
      </EButton>}>
      <ECalendar autoFocus value={selected} onChange={choose} className="border-0 bg-transparent"
        disabled={day => !!((start && day < start) || (end && day > end)
          || (Number(step) > 0 && dayjs(day).diff(base, 'day') % Number(step) !== 0))}/>
      {selected && <div className="border-t p-1">
        <EButton variant="ghost" size="sm" className="w-full" onClick={() => choose()}>清空</EButton>
      </div>}
    </EPopover>
    {/* 原生字段仅用于表单提交、约束校验和 ref，不参与弹层渲染。 */}
    <input {...input} hidden type="date" value={value ?? ''} min={min} max={max} step={step}
      required={required} disabled={disabled} readOnly={readOnly} onChange={event => choose(localDate(event.target.value))}
      onInvalid={event => {
        input.onInvalid?.(event)
        if (event.defaultPrevented) return
        event.preventDefault()
        button.current?.focus()
        setOpen(true)
      }}/>
  </>
}
