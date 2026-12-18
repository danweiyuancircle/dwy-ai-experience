import { useEffect, useId, useRef, useState, type ReactElement, type ReactNode } from 'react'
import { EDatePicker } from './calendar'
import { useForm, useFormContext } from 'react-hook-form'
import { Form, FormField } from '../ui/form'
import { Field, FieldLabel, FieldError } from '../ui/field'
import { Dialog, DialogTrigger, DialogContent, DialogHeader, DialogTitle, DialogDescription, DialogClose, DialogFooter } from '../ui/dialog'
import { AlertDialog, AlertDialogTrigger, AlertDialogContent, AlertDialogTitle, AlertDialogDescription, AlertDialogHeader, AlertDialogCancel, AlertDialogFooter } from '../ui/alert-dialog'
import { Sheet, SheetTrigger, SheetContent, SheetHeader, SheetTitle, SheetDescription, SheetFooter } from '../ui/sheet'
import { Drawer, DrawerTrigger, DrawerContent, DrawerHeader, DrawerTitle, DrawerDescription, DrawerFooter } from '../ui/drawer'
import { cn } from '../cn'
import { EButton, EInput, ESelect, ETextarea } from '../controls'

/** trigger 需支持 ref 与原生事件。传入 open 时由应用负责更新。 */
export interface EDialogProps {
  title: ReactNode
  description?: ReactNode
  trigger?: ReactElement
  open?: boolean
  onOpenChange?: (open: boolean) => void
  children?: ReactNode
  footer?: ReactNode
  className?: string
}

function Panel({title, description, trigger, children, footer, className, locked, ...state}: EDialogProps & {locked?: boolean}) {
  return <Dialog {...state}>
    {trigger && <DialogTrigger asChild>{trigger}</DialogTrigger>}
    <DialogContent showCloseButton={!locked} className={cn('max-h-[95dvh] overflow-auto', className)}
      {...(description == null ? {'aria-describedby': undefined} : {})}>
      <DialogHeader>
        <DialogTitle>{title}</DialogTitle>
        {description != null && <DialogDescription>{description}</DialogDescription>}
      </DialogHeader>
      {children}
      {footer && <DialogFooter>{footer}</DialogFooter>}
    </DialogContent>
  </Dialog>
}

/** 居中对话框，支持受控或由触发器打开。 */
export function EDialog(props: EDialogProps) {
  return <Panel {...props}/>
}

/** 顶部或侧边模态面板，底部操作使用 EDrawer。 */
export function ESheet({side = 'right', title, description, trigger, children, footer, className, ...state}:
  EDialogProps & {side?: 'left' | 'right' | 'top'}) {
  return <Sheet {...state}>
    {trigger && <SheetTrigger asChild>{trigger}</SheetTrigger>}
    <SheetContent side={side} className={className} {...(description == null ? {'aria-describedby': undefined} : {})}>
      <SheetHeader>
        <SheetTitle>{title}</SheetTitle>
        {description != null && <SheetDescription>{description}</SheetDescription>}
      </SheetHeader>
      <div className="overflow-auto px-4 pb-4">{children}</div>
      {footer && <SheetFooter>{footer}</SheetFooter>}
    </SheetContent>
  </Sheet>
}

/** 底部抽屉，支持拖动关闭并保留安全区域。 */
export function EDrawer({title, description, trigger, children, footer, className, ...state}: EDialogProps) {
  return <Drawer {...state}>
    {trigger && <DrawerTrigger asChild>{trigger}</DrawerTrigger>}
    <DrawerContent className={cn('pb-[env(safe-area-inset-bottom)]', className)}
      {...(description == null ? {'aria-describedby': undefined} : {})}>
      <DrawerHeader>
        <DrawerTitle>{title}</DrawerTitle>
        {description != null && <DrawerDescription>{description}</DrawerDescription>}
      </DrawerHeader>
      <div className="overflow-auto px-4 pb-4">{children}</div>
      {footer && <DrawerFooter>{footer}</DrawerFooter>}
    </DrawerContent>
  </Drawer>
}

/** 字段名须唯一，日期为 YYYY-MM-DD，数值也以字符串提交，避免空值变成零。 */
export interface EFormField {
  name: string
  label: string
  type?: 'text' | 'email' | 'password' | 'number' | 'textarea' | 'select' | 'date'
  options?: {label: string; value: string; disabled?: boolean}[]
  placeholder?: string
  required?: boolean
  disabled?: boolean
  validate?: (value: string) => string | undefined
}

/** initialValues 仅在挂载时读取。提交失败应抛出可展示的错误，保留草稿。 */
export interface EFormProps {
  fields: readonly EFormField[]
  initialValues?: Record<string, string>
  onSubmit: (values: Record<string, string>) => void | Promise<void>
  submitText?: string
  className?: string
}

// RHF 把点号和方括号解析为路径，配置式表单对外仍提交扁平字段名。
const fieldKey = (name: string) => 'field_' + encodeURIComponent(name).replaceAll('.', '%2E')

// 仅表单入口传入字段组件，让普通确认框和支付页可裁掉日历及选择器依赖。
function FormFields({id, fields, initialValues, busy}: Pick<EFormProps, 'fields' | 'initialValues'> & {id: string; busy: boolean}) {
  const form = useFormContext<Record<string, string>>()
  return <>
    {fields.map(({name, label, type = 'text', required, placeholder, disabled, options}) => {
      return <FormField key={name} control={form.control} name={fieldKey(name)}
        defaultValue={initialValues?.[name] ?? ''} render={({field}) => {
        const common = {id: id + name, value: field.value, disabled: disabled || busy, placeholder}
        const input = {...common, name, required, onChange: field.onChange}
        return <Field data-disabled={common.disabled}>
          <FieldLabel htmlFor={common.id}>{label}{required && <span aria-hidden className="text-destructive"> *</span>}</FieldLabel>
          {type === 'select' ? <ESelect {...common} options={options ?? []} onChange={field.onChange}/>
            : type === 'date' ? <EDatePicker {...common} name={name} required={required} onChange={field.onChange}/>
            : type === 'textarea' ? <ETextarea {...input}/> : <EInput {...input} type={type}/>}
        </Field>
      }}/>
    })}
  </>
}

type SubmitProps = EFormProps & {
  Fields?: typeof FormFields
  onSaved?: () => void
  onBusy?: (busy: boolean) => void
  destructive?: boolean
  cancelText?: string
  confirm?: boolean
}

function SubmitForm({Fields, fields, initialValues, onSubmit, submitText = '保存', className, onSaved,
  onBusy, destructive, confirm, cancelText = '取消'}: SubmitProps) {
  const id = useId()
  const submitting = useRef(false)
  const mounted = useRef(true)
  // 受控弹窗可能在等待保存时被宿主切换，旧响应不能关闭新弹窗。
  useEffect(() => {
    mounted.current = true
    return () => { mounted.current = false }
  }, [])
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const form = useForm<Record<string, string>>()
  const Footer = confirm ? AlertDialogFooter : onSaved ? DialogFooter : 'div'
  return <Form {...form}><form className={cn('grid gap-4', className)} aria-busy={busy} onSubmit={async event => {
    event.preventDefault()
    if (submitting.current) return
    const submitted: Record<string, string> = Object.create(null)
    for (const field of fields) {
      if (field.disabled) continue
      const value = form.getValues(fieldKey(field.name)) ?? ''
      const issue = field.required && !value.trim() ? '请填写' + field.label : field.validate?.(value)
      if (issue) {
        setError(issue)
        document.getElementById(id + field.name)?.focus()
        return
      }
      submitted[field.name] = value
    }
    submitting.current = true
    setBusy(true)
    onBusy?.(true)
    setError('')
    try {
      await onSubmit(submitted)
    } catch (reason) {
      setError(reason instanceof Error && reason.message ? reason.message : '操作失败，请重试')
      return
    } finally {
      submitting.current = false
      setBusy(false)
      if (mounted.current) onBusy?.(false)
    }
    if (mounted.current) onSaved?.()
  }}>
    {Fields && <Fields id={id} fields={fields} initialValues={initialValues} busy={busy}/>}
    {error && <FieldError>{error}</FieldError>}
    <Footer className="flex justify-end gap-2">
      {confirm ? <AlertDialogCancel type="button" disabled={busy}>{cancelText}</AlertDialogCancel>
        : onSaved && <DialogClose asChild><EButton type="button" variant="outline" disabled={busy}>{cancelText}</EButton></DialogClose>}
      <EButton type="submit" loading={busy} variant={destructive ? 'destructive' : 'default'}>{submitText}</EButton>
    </Footer>
  </form></Form>
}

/** 配置式表单，复杂布局可直接组合基础控件。 */
export function EForm(props: EFormProps) {
  return <SubmitForm {...props} Fields={FormFields}/>
}

function SubmitDialog({ Fields, fields, initialValues, onSubmit, submitText, destructive, cancelText, children, confirm,
  open, onOpenChange, ...panel }: Omit<EDialogProps,'footer'> & SubmitProps) {
  const [shown, setShown] = useState(false)
  const [busy, setBusy] = useState(false)
  useEffect(() => {
    if (open === false) setBusy(false)
  }, [open])
  const change = (next: boolean) => {
    if (open === undefined) setShown(next)
    onOpenChange?.(next)
  }
  const state = {open: open ?? shown, onOpenChange: (next: boolean) => { if (!busy) change(next) }}
  const form = <SubmitForm {...{Fields, fields, initialValues, onSubmit, submitText, destructive, cancelText, confirm}}
    onSaved={() => change(false)} onBusy={setBusy}/>
  if (confirm) return <AlertDialog {...state}>
    {panel.trigger && <AlertDialogTrigger asChild>{panel.trigger}</AlertDialogTrigger>}
    <AlertDialogContent className={panel.className}>
      <AlertDialogHeader>
        <AlertDialogTitle>{panel.title}</AlertDialogTitle>
        <AlertDialogDescription className={panel.description == null ? 'sr-only' : undefined}>
          {panel.description ?? '确认后执行此操作'}
        </AlertDialogDescription>
      </AlertDialogHeader>
      {children}
      {form}
    </AlertDialogContent>
  </AlertDialog>
  return <Panel {...panel} {...state} locked={busy}>
    {children}
    {form}
  </Panel>
}

/** 弹窗每次打开重新初始化，提交期间阻止关闭，仅成功后关闭。 */
export function EFormDialog(props: Omit<EDialogProps,'footer'> & EFormProps) {
  return <SubmitDialog {...props} Fields={FormFields}/>
}

/** 仅在明确确认后执行操作，可用 destructive 强调不可逆后果。 */
export function EConfirmDialog({onConfirm, confirmText = '确认', ...props}: Omit<EDialogProps,'footer'> & {
  onConfirm: () => void | Promise<void>
  confirmText?: string
  cancelText?: string
  destructive?: boolean
}) {
  return <SubmitDialog {...props} confirm fields={[]} onSubmit={() => onConfirm()} submitText={confirmText}/>
}
