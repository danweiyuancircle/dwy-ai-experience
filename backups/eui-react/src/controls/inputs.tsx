import type { ComponentProps, ReactNode } from 'react'
import { cn } from '../cn'
import { Button } from '../ui/button'
import { Checkbox } from '../ui/checkbox'
import { Label } from '../ui/label'
import { RadioGroup, RadioGroupItem } from '../ui/radio-group'
import { Slider } from '../ui/slider'
import { Spinner } from '../ui/spinner'
import { Switch } from '../ui/switch'

/** 原生事件及表单约束直接沿用 shadcn/ui。 */
export { Input as EInput } from '../ui/input'
export { Textarea as ETextarea } from '../ui/textarea'
export { Spinner as ESpinner } from '../ui/spinner'

export const focus = 'outline-none focus-visible:border-ring focus-visible:ring-[3px] focus-visible:ring-ring/50 disabled:pointer-events-none disabled:opacity-50 aria-invalid:border-destructive aria-invalid:ring-destructive/20'

/** 默认不提交表单，asChild 只接收一个可交互元素；loading 时阻止重复激活。 */
export function EButton({ loading, disabled, asChild, children, ...props }: ComponentProps<typeof Button> & { loading?: boolean }) {
  const busy = disabled || loading
  if (asChild) {
    return <Button {...props} asChild aria-busy={loading} aria-disabled={busy || props['aria-disabled']}
      onClickCapture={busy ? event => { event.preventDefault(); event.stopPropagation() } : props.onClickCapture}>
      {children}
    </Button>
  }
  return <Button type="button" {...props} aria-busy={loading} disabled={busy}>
    {loading && <Spinner aria-hidden />}{children}
  </Button>
}

function withLabel(control: ReactNode, children: ReactNode) {
  return children == null ? control : <Label>{control}{children}</Label>
}

/** checked 支持 indeterminate，用户点击混合状态后回传 true。 */
export function ECheckbox({ onChange, children, ...props }:
  Omit<ComponentProps<typeof Checkbox>, 'asChild' | 'onChange' | 'onCheckedChange'> & { onChange?: (checked: boolean) => void }) {
  return withLabel(<Checkbox {...props} onCheckedChange={next => onChange?.(next === true)} />, children)
}

/** 开关使用 checked/defaultChecked，children 作为可点击标签。 */
export function ESwitch({ onChange, children, ...props }:
  Omit<ComponentProps<typeof Switch>, 'asChild' | 'onChange' | 'onCheckedChange'> & { onChange?: (checked: boolean) => void }) {
  return withLabel(<Switch {...props} onCheckedChange={onChange} />, children)
}

/** 值在同一组选项内唯一，label 同时用作搜索文本。 */
export interface EOption<V extends string | number = string | number> {
  label: string
  value: V
  disabled?: boolean
}

/** 单选组保留原始选项值类型，原生表单要求选项值转成字符串后仍唯一。 */
export function ERadio<V extends string | number>({ options, value, defaultValue, onChange, className, name, ...props }:
  Omit<ComponentProps<typeof RadioGroup>, 'children' | 'value' | 'defaultValue' | 'onValueChange' | 'onChange'> &
  { options: readonly EOption<V>[]; value?: V; defaultValue?: V; onChange?: (value: V) => void }) {
  return <RadioGroup {...props} name={name} value={value?.toString()}
    defaultValue={defaultValue?.toString()}
    onValueChange={v => onChange?.(options.find(option => String(option.value) === v)!.value)} className={cn('flex flex-wrap gap-4', className)}>
    {options.map(option => <Label key={option.value}>
      <RadioGroupItem value={String(option.value)} disabled={option.disabled} />{option.label}
    </Label>)}
  </RadioGroup>
}

type SliderValue<T> = { value?: T; defaultValue?: T; onChange?: (value: T) => void; onCommit?: (value: T) => void }
type SliderProps = Omit<ComponentProps<typeof Slider>, 'value' | 'defaultValue' | 'onChange' | 'onValueChange' | 'onValueCommit' | 'children'>

/** 数值模式回传单值，数组模式保留多滑块和区间；onCommit 用于拖动完成后提交。 */
export function ESlider(props: SliderProps & SliderValue<number>): ReactNode
export function ESlider(props: SliderProps & SliderValue<number[]>): ReactNode
export function ESlider<T extends number | number[]>({ value, defaultValue, onChange, onCommit, ...props }: SliderProps & SliderValue<T>) {
  const multiple = Array.isArray(value ?? defaultValue)
  const values = (v?: number | number[]) => typeof v === 'number' ? [v] : v
  // 上游未指定值时会创建两个滑块，EUI 未指定区间的调用始终使用单值。
  return <Slider {...props} value={values(value)} defaultValue={values(defaultValue) ?? (value === undefined ? [props.min ?? 0] : undefined)}
    onValueChange={next => onChange?.((multiple ? next : next[0]) as T)}
    onValueCommit={next => onCommit?.((multiple ? next : next[0]) as T)} />
}
