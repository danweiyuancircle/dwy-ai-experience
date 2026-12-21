import type { ComponentProps, ReactNode } from 'react'
import { Accordion, AccordionContent, AccordionItem, AccordionTrigger } from '../ui/accordion'
import { Alert, AlertDescription, AlertTitle } from '../ui/alert'
import { Avatar, AvatarFallback, AvatarImage } from '../ui/avatar'
import { Badge } from '../ui/badge'
import { Card, CardContent, CardDescription, CardFooter, CardHeader, CardTitle } from '../ui/card'
import { Empty, EmptyContent, EmptyDescription, EmptyHeader, EmptyTitle } from '../ui/empty'
import { Progress } from '../ui/progress'
import { Skeleton } from '../ui/skeleton'
import { Tabs, TabsContent, TabsList, TabsTrigger } from '../ui/tabs'
import { cn } from '../cn'

/** 键盘快捷键提示。 */
export { Kbd as EKbd } from '../ui/kbd'
/** 默认用作装饰性分隔线。 */
export { Separator as ESeparator } from '../ui/separator'

type WithHeading = Omit<ComponentProps<'div'>, 'title'> & { title?: ReactNode; description?: ReactNode }

/** 内容卡片，标题、说明和操作区均可省略。 */
export function ECard({ title, description, children, footer, ...props }: WithHeading & { footer?: ReactNode }) {
  return <Card {...props}>
    {(title != null || description != null) && <CardHeader>
      {title != null && <CardTitle>{title}</CardTitle>}
      {description != null && <CardDescription>{description}</CardDescription>}
    </CardHeader>}
    {children != null && <CardContent>{children}</CardContent>}
    {footer != null && <CardFooter className="gap-2">{footer}</CardFooter>}
  </Card>
}

/** 空状态，可传入操作按钮作为 children。 */
export function EEmpty({ title = '暂无数据', description, children, ...props }: WithHeading) {
  return <Empty {...props}>
    <EmptyHeader>
      <EmptyTitle>{title}</EmptyTitle>
      {description != null && <EmptyDescription>{description}</EmptyDescription>}
    </EmptyHeader>
    {children != null && <EmptyContent>{children}</EmptyContent>}
  </Empty>
}

/** 行内提示；仅需立即播报时设置 role="alert"。 */
export function EAlert({ title, children, ...props }:
  Omit<ComponentProps<'div'>, 'title'> & { title?: ReactNode; variant?: 'default' | 'destructive' }) {
  return <Alert role="status" {...props}>
    {title != null && <AlertTitle>{title}</AlertTitle>}
    {children != null && <AlertDescription>{children}</AlertDescription>}
  </Alert>
}

const statusColors = {
  success: 'bg-success text-success-foreground',
  warning: 'bg-warning text-warning-foreground',
  info: 'bg-info text-info-foreground',
  error: 'bg-error text-error-foreground',
}

/** 短文本标签，状态需带具体文案。 */
export function EBadge({ variant = 'default', className, ...props }: ComponentProps<'span'> & {
  variant?: 'default' | 'secondary' | 'destructive' | 'outline' | 'ghost' | 'link' | keyof typeof statusColors
}) {
  if (variant === 'success' || variant === 'warning' || variant === 'info' || variant === 'error') {
    return <Badge className={cn(statusColors[variant], className)} {...props}/>
  }
  return <Badge variant={variant} className={className} {...props}/>
}

/** 骨架屏尺寸由 className 提供。 */
export function ESkeleton(props: ComponentProps<'div'>) {
  return <Skeleton aria-hidden {...props}/>
}

/** 加载头像失败时显示 fallback，未提供时取 alt 首字。 */
export function EAvatar({ src, alt, fallback, ...props }:
  Omit<ComponentProps<typeof Avatar>, 'children'> & { src?: string; alt: string; fallback?: ReactNode }) {
  return <Avatar {...props}>
    {src && <AvatarImage src={src} alt={alt} />}
    <AvatarFallback role="img" aria-label={alt}>{fallback ?? Array.from(alt)[0]}</AvatarFallback>
  </Avatar>
}

/** 进度值为 0 至 100，由调用方提供可访问名称。 */
export function EProgress({ value, ...props }: Omit<ComponentProps<typeof Progress>, 'value' | 'max' | 'children'> & { value: number }) {
  return <Progress value={value} aria-valuenow={value} {...props}/>
}

/** 选项值必须唯一。可省略内容，仅在外部按值渲染。 */
export interface EPanelItem {
  value: string
  label: ReactNode
  content?: ReactNode
  disabled?: boolean
}

type PanelProps<T> = {
  items: readonly EPanelItem[]
  value?: T
  defaultValue?: T
  onChange?: (value: T) => void
  className?: string
  'aria-label'?: string
}

/** 单选标签页，默认激活第一个可用选项。 */
export function ETabs({ items, value, defaultValue, onChange, className, 'aria-label': label }: PanelProps<string>) {
  return <Tabs className={className} value={value} defaultValue={defaultValue ?? items.find(item => !item.disabled)?.value} onValueChange={onChange}>
    <TabsList aria-label={label} className="max-w-full overflow-auto">
      {items.map(item => <TabsTrigger key={item.value} value={item.value} disabled={item.disabled}>{item.label}</TabsTrigger>)}
    </TabsList>
    {items.map(item => item.content != null && <TabsContent key={item.value} value={item.value}>{item.content}</TabsContent>)}
  </Tabs>
}

/** 默认单开，收起时回传空字符串；multiple 模式以数组表示所有展开项。 */
export function EAccordion(props: (PanelProps<string> & { multiple?: false; collapsible?: boolean }) |
  (PanelProps<string[]> & { multiple: true })) {
  const children = props.items.map(item =>
    <AccordionItem key={item.value} value={item.value} disabled={item.disabled}>
      <AccordionTrigger>{item.label}</AccordionTrigger>
      <AccordionContent>{item.content}</AccordionContent>
    </AccordionItem>)
  const shared = { className: props.className, 'aria-label': props['aria-label'], children }
  return props.multiple
    ? <Accordion {...shared} type="multiple" value={props.value} defaultValue={props.defaultValue} onValueChange={props.onChange}/>
    : <Accordion {...shared} type="single" collapsible={props.collapsible ?? true} value={props.value} defaultValue={props.defaultValue} onValueChange={props.onChange}/>
}
