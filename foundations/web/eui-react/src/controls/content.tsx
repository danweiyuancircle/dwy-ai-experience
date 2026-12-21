import type { ComponentProps, ReactNode } from 'react'
import { Fragment } from 'react'
import { Breadcrumb, BreadcrumbItem, BreadcrumbLink, BreadcrumbList, BreadcrumbPage, BreadcrumbSeparator } from '../ui/breadcrumb'
import { Item, ItemActions, ItemContent, ItemDescription, ItemMedia, ItemTitle } from '../ui/item'
import { cn } from '../cn'

/** 文档标题层级决定语义和默认字号。 */
export function EHeading({ level = 2, className, ...props }: ComponentProps<'h2'> & { level?: 1 | 2 | 3 | 4 | 5 | 6 }) {
  const Heading = `h${level}` as const
  return <Heading {...props} className={cn('font-semibold tracking-tight',
    ['text-4xl font-bold', 'text-3xl', 'text-2xl', 'text-xl', 'text-lg', 'text-base'][level - 1], className)} />
}

/** 行内文本使用主题语义色。 */
export function EText({ tone = 'default', className, ...props }: ComponentProps<'span'> & { tone?: 'default' | 'muted' | 'destructive' }) {
  return <span {...props} className={cn(tone === 'muted' && 'text-muted-foreground', tone === 'destructive' && 'text-destructive', className)} />
}

/** 最后一项标记为当前页；链接由调用方提供可信地址。 */
export function EBreadcrumb({ items, className, ...props }: Omit<ComponentProps<'nav'>, 'children'> & { items: readonly { label: ReactNode; href?: string }[] }) {
  return <Breadcrumb aria-label="面包屑" {...props} className={className}>
    <BreadcrumbList>
      {items.map(({ label, href }, index) => <Fragment key={index}>
        {index > 0 && <BreadcrumbSeparator/>}
        <BreadcrumbItem>
          {index === items.length - 1
            ? <BreadcrumbPage>{label}</BreadcrumbPage>
            : href ? <BreadcrumbLink href={href}>{label}</BreadcrumbLink> : label}
        </BreadcrumbItem>
      </Fragment>)}
    </BreadcrumbList>
  </Breadcrumb>
}

/** 列表项允许自定义图标、正文与尾部操作。 */
export function EItem({ title, icon, description, actions, className, children, ...props }:
  Omit<ComponentProps<'div'>, 'title'> & { title: ReactNode; icon?: ReactNode; description?: ReactNode; actions?: ReactNode }) {
  return <Item variant="outline" className={className} {...props}>
    {icon != null && <ItemMedia>{icon}</ItemMedia>}
    <ItemContent className="min-w-0">
      <ItemTitle>{title}</ItemTitle>
      {description != null && <ItemDescription>{description}</ItemDescription>}
      {children}
    </ItemContent>
    {actions != null && <ItemActions>{actions}</ItemActions>}
  </Item>
}

/** 统计项由调用方按业务单位、币种与区域格式化。 */
export function EStatistic({ title, value, prefix, suffix, className }: {
  title: ReactNode; value: ReactNode; prefix?: ReactNode; suffix?: ReactNode; className?: string
}) {
  return <dl className={cn('grid gap-1', className)}>
    <dt className="text-sm text-muted-foreground">{title}</dt>
    <dd className="flex items-baseline gap-1 text-2xl font-semibold tabular-nums">{prefix}{value}{suffix}</dd>
  </dl>
}

/** 键值详情列表，值可直接传入 E 组件。 */
export function EDescriptions({ items, className, ...props }: Omit<ComponentProps<'dl'>, 'children'> & {
  items: readonly { label: ReactNode; value: ReactNode }[]
}) {
  return <dl {...props} className={cn('divide-y text-sm', className)}>
    {items.map(({ label, value }, index) => <div key={index} className="grid grid-cols-[minmax(0,1fr)_minmax(0,2fr)] gap-4 py-2">
      <dt className="text-muted-foreground">{label}</dt>
      <dd className="wrap-anywhere">{value}</dd>
    </div>)}
  </dl>
}
