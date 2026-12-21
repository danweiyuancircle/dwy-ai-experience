import { useRef, useState, type ComponentProps, type ReactNode } from 'react'
import { Minus, Plus } from 'lucide-react'
import { ButtonGroup as EButtonGroup } from '../ui/button-group'
import { InputGroup, InputGroupAddon, InputGroupInput } from '../ui/input-group'
import { InputOTP, InputOTPGroup, InputOTPSlot } from '../ui/input-otp'
import { Toggle } from '../ui/toggle'
import { ToggleGroup, ToggleGroupItem } from '../ui/toggle-group'
import { cn } from '../cn'
import { EButton, EInput, type EOption } from './inputs'

/** 沿用上游按钮分组，支持水平与垂直方向。 */
export { EButtonGroup }

/** prefix 和 suffix 显示在输入框两侧，className 控制整体宽度。 */
export function EInputGroup({ className, prefix, suffix, ...props }: Omit<ComponentProps<typeof InputGroupInput>, 'prefix'> & { prefix?: ReactNode; suffix?: ReactNode }) {
  return <InputGroup className={className}>
    <InputGroupInput {...props} />
    {prefix != null && <InputGroupAddon align="inline-start">{prefix}</InputGroupAddon>}
    {suffix != null && <InputGroupAddon align="inline-end">{suffix}</InputGroupAddon>}
  </InputGroup>
}

type InputValue<T> = Omit<ComponentProps<'input'>, 'type' | 'value' | 'defaultValue' | 'onChange'> & {
  value?: T
  defaultValue?: T
  onChange?: (value: T) => void
}

/** 数字验证码保留前导零，粘贴时过滤分隔符。 */
export function EPinInput({ length = 6, ...props }: Omit<ComponentProps<typeof InputOTP>, 'maxLength' | 'render' | 'children'> & { length?: number }) {
  return <InputOTP maxLength={length} inputMode="numeric" pattern="[0-9]*" pasteTransformer={text => text.replace(/\D/g, '')} {...props}>
    <InputOTPGroup>
      {Array.from({ length }, (_, i) => <InputOTPSlot key={i} index={i} />)}
    </InputOTPGroup>
  </InputOTP>
}

/** 通过原生步进处理小数和范围，清空时 onChange 接收 undefined。 */
export function ENumberField(props: Omit<InputValue<number | undefined>, 'ref' | 'step'> & { step?: number }) {
  const { value, defaultValue, onChange, className, min, max, step = 1, ...input } = props
  const ref = useRef<HTMLInputElement>(null)
  const [local, setLocal] = useState(defaultValue)
  const current = 'value' in props ? value : local
  function update(next: number) {
    const result = Number.isNaN(next) ? undefined : next
    setLocal(result)
    onChange?.(result)
  }
  function increment(direction: number) {
    const el = ref.current!
    el.stepUp(direction)
    const next = el.valueAsNumber
    if ('value' in props) el.value = current === undefined ? '' : String(current)
    if (current !== next) update(next)
  }
  const locked = input.disabled || input.readOnly
  return <EButtonGroup className={cn('w-fit', className)}>
    <EButton aria-label="减少" variant="outline" size="icon" disabled={locked || (min != null && current != null && current <= Number(min))} onClick={() => increment(-1)}><Minus /></EButton>
    <EInput {...input} ref={ref} type="number" min={min} max={max} step={step} value={current ?? ''}
      onChange={event => update(event.target.valueAsNumber)}
      className="w-20 rounded-none text-center tabular-nums [appearance:textfield] [&::-webkit-inner-spin-button]:appearance-none" />
    <EButton aria-label="增加" variant="outline" size="icon" disabled={locked || (max != null && current != null && current >= Number(max))} onClick={() => increment(1)}><Plus /></EButton>
  </EButtonGroup>
}

/** 独立切换按钮，使用 pressed 和 onChange。 */
export function EToggle({ onChange, ...props }: Omit<ComponentProps<typeof Toggle>, 'onPressedChange' | 'onChange'> & { onChange?: (value: boolean) => void }) {
  return <Toggle {...props} onPressedChange={onChange} />
}

type ToggleValue<T> = { value?: T; defaultValue?: T; onChange?: (value: T) => void }

/** 同组切换按钮使用非空字符串值，单选取消返回空字符串。 */
export function EToggleGroup({ options, multiple, value, defaultValue, onChange, ...props }:
  Omit<ComponentProps<typeof ToggleGroup>, 'children' | 'type' | 'value' | 'defaultValue' | 'onChange' | 'onValueChange'> & {
    options: readonly EOption<string>[]
  } & (({ multiple: true } & ToggleValue<string[]>) | ({ multiple?: false } & ToggleValue<string>))) {
  const children = options.map(option => <ToggleGroupItem key={option.value} value={option.value} disabled={option.disabled}>{option.label}</ToggleGroupItem>)
  return multiple
    ? <ToggleGroup {...props} type="multiple" value={value} defaultValue={defaultValue} onValueChange={onChange}>{children}</ToggleGroup>
    : <ToggleGroup {...props} type="single" value={value} defaultValue={defaultValue} onValueChange={onChange}>{children}</ToggleGroup>
}
