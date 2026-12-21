import { useId, useRef, useState, type ComponentProps, type ReactNode } from 'react'
import { Autocomplete } from '@base-ui/react/autocomplete'
import { ComboboxContent, ComboboxEmpty, ComboboxInput, ComboboxList } from '../ui/combobox'
import { X } from 'lucide-react'
import { cn } from '../cn'
import { EButton, EInput, ERadio, type EOption } from './inputs'
import { EBadge } from './display'
import { useRemoteOptions } from './useRemoteOptions'

import { Field, FieldDescription, FieldError, FieldLabel } from '../ui/field'
import { NativeSelect, NativeSelectOption } from '../ui/native-select'
import { InputGroup, InputGroupInput } from '../ui/input-group'

/** 关联原生标签与输入控件。 */
export { Label as ELabel } from '../ui/label'

/** htmlFor 指向子控件 id。传入错误时优先显示错误，提示区 id 为控件 id 加 -hint。 */
export function EField({ htmlFor, label, description, error, children, ...props }: ComponentProps<typeof Field> & {
  htmlFor: string; label: ReactNode; description?: ReactNode; error?: ReactNode
}) {
  const hint = htmlFor + '-hint'
  return <Field data-invalid={!!error} {...props}>
    <FieldLabel htmlFor={htmlFor}>{label}</FieldLabel>
    {children}
    {error ? <FieldError id={hint}>{error}</FieldError> : description != null && <FieldDescription id={hint}>{description}</FieldDescription>}
  </Field>
}

/** 系统原生下拉控件，onChange 沿用原生事件和字符串值。 */
export function ENativeSelect({ options, ...props }: Omit<ComponentProps<typeof NativeSelect>, 'children'> & { options: readonly EOption[] }) {
  return <NativeSelect {...props}>
    {options.map(item => <NativeSelectOption key={item.value} value={item.value} disabled={item.disabled}>{item.label}</NativeSelectOption>)}
  </NativeSelect>
}

/** 自由输入或选择建议。受控场景使用 onValueChange 接收两种值，onChange 仅转发输入事件。 */
export function EAutocomplete({ options, remoteMethod, value, defaultValue, onValueChange, name, ...props }:
  Omit<ComponentProps<typeof ComboboxInput>, 'list' | 'value' | 'defaultValue'> & {
    value?: string
    defaultValue?: string
    onValueChange?: (text: string) => void
    options: readonly EOption<string>[]
    remoteMethod?: (query: string, signal: AbortSignal) => Promise<readonly EOption<string>[]>
  }) {
  const [query, setQuery] = useState<string>()
  const result = useRemoteOptions(query, remoteMethod)
  const items = remoteMethod && query !== undefined ? result?.items ?? [] : options
  return <Autocomplete.Root items={items} value={value} defaultValue={defaultValue} name={name}
    itemToStringValue={item => item.value} filter={remoteMethod ? null : undefined}
    onValueChange={text => { setQuery(text); onValueChange?.(text) }}>
    <ComboboxInput showTrigger={false} {...props}/>
    <ComboboxContent>
      <ComboboxEmpty>{result?.error ? '加载失败，请重新输入' : remoteMethod && query !== undefined && !result ? '加载中…' : '暂无选项'}</ComboboxEmpty>
      <ComboboxList>
        {(item: EOption<string>) => <Autocomplete.Item key={item.value} value={item} disabled={item.disabled}
          className="rounded-sm px-2 py-1.5 text-sm data-highlighted:bg-accent data-disabled:opacity-50">{item.label}</Autocomplete.Item>}
      </ComboboxList>
    </ComboboxContent>
  </Autocomplete.Root>
}

type TextProps<T> = Omit<ComponentProps<'input'>, 'type' | 'value' | 'defaultValue' | 'onChange' | 'max' | 'onKeyDown' | 'ref'> & {
  value?: T; defaultValue?: T; onChange?: (value: T) => void
}

/** 使用回车添加标签，空输入按退格删除末项，表单按同名多值提交。 */
export function ETagsInput({ value, defaultValue = [], onChange, max, disabled, readOnly, className, name, ...props }: TextProps<string[]> & { max?: number }) {
  const [local, setLocal] = useState(defaultValue)
  const [draft, setDraft] = useState('')
  const tags = value ?? local
  const full = max != null && tags.length >= max
  const update = (next: string[]) => {
    setLocal(next)
    onChange?.(next)
  }
  return <InputGroup className={cn('h-auto min-h-9 flex-wrap gap-1 px-2 py-1', disabled && 'opacity-50', className)}>
    {tags.map(tag => <EBadge variant="secondary" key={tag}>
      {name && <input type="hidden" name={name} value={tag} disabled={disabled} />}
      {tag}
      {!readOnly && <EButton variant="ghost" size="icon-xs" disabled={disabled} className="size-4" aria-label={'移除 ' + tag}
        onClick={() => update(tags.filter(item => item !== tag))}><X className="size-3" /></EButton>}
    </EBadge>)}
    <InputGroupInput {...props} disabled={disabled} readOnly={readOnly || full} required={props.required && tags.length === 0}
      className="h-6 min-w-16 px-1" value={draft} onChange={event => setDraft(event.target.value)}
      onKeyDown={event => {
        if (readOnly || event.nativeEvent.isComposing) return
        if (event.key === 'Backspace' && !draft && tags.length) update(tags.slice(0, -1))
        if (event.key !== 'Enter' || !draft) return
        event.preventDefault()
        const tag = draft.trim()
        if (tag && !tags.includes(tag) && !full) update([...tags, tag])
        setDraft('')
      }} />
  </InputGroup>
}

/** 输入前缀后按名称或值过滤，方向键选择，回车插入前缀和值。 */
export function EMention({ value, defaultValue = '', onChange, options, prefix = '@', className, onBlur, ...props }:
  Omit<TextProps<string>, 'prefix'> & { options: readonly EOption<string>[]; prefix?: string }) {
  const id = useId()
  const ref = useRef<HTMLInputElement>(null)
  const [local, setLocal] = useState(defaultValue)
  const [cursor, setCursor] = useState<number | null>(null)
  const [index, setIndex] = useState(0)
  const text = value ?? local
  const before = text.slice(0, cursor ?? 0)
  const start = before.lastIndexOf(prefix)
  const query = before.slice(start + prefix.length).toLowerCase()
  const items = start < 0 || /\s/.test(query) || props.readOnly || props.disabled ? [] :
    options.filter(item => !item.disabled && (item.label.toLowerCase().includes(query) || item.value.toLowerCase().includes(query)))
  const active = index < items.length ? index : 0
  const update = (next: string) => {
    setLocal(next)
    onChange?.(next)
  }
  function insert(option: EOption<string>) {
    if (cursor == null) return
    const head = text.slice(0, start) + prefix + option.value + ' '
    update(head + text.slice(cursor))
    setCursor(null)
    requestAnimationFrame(() => ref.current?.setSelectionRange(head.length, head.length))
  }
  return <div className={cn('relative', className)}>
    <EInput {...props} ref={ref} value={text} role="combobox" aria-autocomplete="list" aria-expanded={!!items.length}
      aria-controls={items.length ? id : undefined} aria-activedescendant={items.length ? id + active : undefined}
      onBlur={event => { setCursor(null); onBlur?.(event) }}
      onChange={event => {
        setCursor(event.target.selectionStart)
        setIndex(0)
        update(event.target.value)
      }}
      onKeyDown={event => {
        if (!items.length || event.nativeEvent.isComposing) return
        if (event.key === 'Escape' || event.key === 'ArrowLeft' || event.key === 'ArrowRight') setCursor(null)
        if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
          event.preventDefault()
          setIndex((active + (event.key === 'ArrowDown' ? 1 : -1) + items.length) % items.length)
        }
        if (event.key === 'Enter') {
          event.preventDefault()
          insert(items[active])
        }
      }} />
    {!!items.length && <ul role="listbox" id={id} className="absolute z-50 mt-1 max-h-56 w-full overflow-auto rounded-md border bg-popover p-1 text-sm text-popover-foreground shadow-md">
      {items.map((item, i) => <li key={item.value} id={id + i} role="option" aria-selected={i === active}
        className="cursor-pointer rounded-sm px-2 py-1.5 hover:bg-accent aria-selected:bg-accent"
        onMouseDown={event => event.preventDefault()} onClick={() => insert(item)}>{item.label}</li>)}
    </ul>}
  </div>
}

/** 单选与短文本问卷，答案按问题 key 更新，提交和校验由外层表单处理。 */
export function EQuestionnaire({ questions, value, defaultValue = {}, onChange, className }: {
  questions: readonly { key: string; label: string; options?: readonly EOption<string>[] }[]
  value?: Record<string, string>; defaultValue?: Record<string, string>
  onChange?: (answers: Record<string, string>) => void; className?: string
}) {
  const [local, setLocal] = useState(defaultValue)
  const answers = value ?? local
  return <div className={cn('grid gap-5', className)}>
    {questions.map(({ key, label, options }) => {
      function change(answer: string) {
        const next = { ...answers, [key]: answer }
        setLocal(next)
        onChange?.(next)
      }
      return <fieldset key={key}>
        <legend className="mb-2 text-sm font-medium">{label}</legend>
        {options
          ? <ERadio name={key} aria-label={label} options={options} value={answers[key] ?? ''} onChange={change} />
          : <EInput name={key} aria-label={label} value={answers[key] ?? ''} onChange={event => change(event.target.value)} />}
      </fieldset>
    })}
  </div>
}
