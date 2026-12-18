import { useEffect, useState, type ReactNode } from 'react'
import { RadioGroup } from 'radix-ui'
import { Star } from 'lucide-react'
import { Carousel, CarouselContent, CarouselItem, CarouselPrevious, CarouselNext, type CarouselApi } from '../ui/carousel'
import { NavigationMenu, NavigationMenuItem, NavigationMenuList, NavigationMenuTrigger, NavigationMenuContent, NavigationMenuLink, navigationMenuTriggerStyle } from '../ui/navigation-menu'
import { Tabs, TabsContent, TabsList, TabsTrigger } from '../ui/tabs'
import { cn } from '../cn'
import { focus } from './inputs'

type Steps = { items: readonly { id?: string | number; title: ReactNode; description?: ReactNode; disabled?: boolean }[]; className?: string }
type Choice = { value?: number; defaultValue?: number; onChange?: (value: number) => void; 'aria-label'?: string }

/** 时间线按数组顺序展示。 */
export function ETimeline({ items, className }: Steps) {
  return <ol className={cn('ml-1 border-l', className)}>
    {items.map((item, index) => <li key={item.id ?? index} className="relative pb-5 pl-5 text-sm last:pb-0">
      <span className="absolute top-1 -left-1.5 size-3 rounded-full border-2 border-background bg-primary" />
      <div className="font-medium">{item.title}</div>
      {item.description != null && <div className="mt-1 text-muted-foreground">{item.description}</div>}
    </li>)}
  </ol>
}

/** 步骤索引从 0 开始，当前步骤显示其说明。禁用步骤不可跳转。 */
export function EStepper({ items, value, defaultValue, onChange, className, 'aria-label': label = '步骤' }: Steps & Choice) {
  return <Tabs className={className} value={value?.toString()} defaultValue={String(defaultValue ?? items.findIndex(item => !item.disabled))} onValueChange={v => onChange?.(Number(v))}>
    <TabsList aria-label={label} className="flex max-w-full items-center gap-4 overflow-x-auto py-1">
      {items.map((item, index) => <TabsTrigger key={index} value={String(index)} disabled={item.disabled}
        className={cn(focus, 'group inline-flex items-center gap-2 rounded-md text-sm whitespace-nowrap text-muted-foreground data-[state=active]:text-foreground')}>
        <span className="grid size-6 place-items-center rounded-full bg-muted text-xs group-data-[state=active]:bg-primary group-data-[state=active]:text-primary-foreground">{index + 1}</span>
        {item.title}
      </TabsTrigger>)}
    </TabsList>
    {items.map((item, index) => <TabsContent key={index} value={String(index)} className={cn(focus, 'mt-2 text-sm text-muted-foreground')}>{item.description}</TabsContent>)}
  </Tabs>
}

/** 评分从 1 到 max，支持方向键选择。 */
export function ERate({ value, defaultValue = 0, onChange, max = 5, disabled, className, 'aria-label': label = '评分' }:
  Choice & { max?: number; disabled?: boolean; className?: string }) {
  const [local, setLocal] = useState(defaultValue)
  const rating = value ?? local
  return <RadioGroup.Root aria-label={label} className={cn('inline-flex gap-1', className)}
    disabled={disabled} value={String(rating)} onValueChange={v => { setLocal(Number(v)); onChange?.(Number(v)) }}>
    {Array.from({ length: max }, (_, i) => <RadioGroup.Item key={i} value={String(i + 1)}
      aria-label={`${i + 1} 分`} className={cn(focus, 'rounded-sm')}>
      <Star aria-hidden className={cn('size-5', i < rating ? 'fill-primary text-primary' : 'text-muted-foreground')} />
    </RadioGroup.Item>)}
  </RadioGroup.Root>
}

/** 手动轮播，方向键仅在轮播容器或导航按钮聚焦时生效。 */
export function ECarousel({ items, className, 'aria-label': label = '轮播' }: {
  items: readonly ReactNode[]; className?: string; 'aria-label'?: string
}) {
  const [api, setApi] = useState<CarouselApi>()
  const [index, setIndex] = useState(0)
  useEffect(() => {
    if (!api) return
    const sync = () => setIndex(api.selectedScrollSnap())
    sync()
    api.on('select', sync).on('reInit', sync)
    return () => { api.off('select', sync).off('reInit', sync) }
  }, [api])
  if (!items.length) return null
  return <Carousel setApi={setApi} opts={{ loop: true }} aria-roledescription="轮播" aria-label={label} tabIndex={0}
    className={cn(focus, 'grid gap-3 rounded-md', className)}
    onKeyDownCapture={event => {
      if (event.target !== event.currentTarget && !(event.target as Element).hasAttribute('data-slide-nav')) return
      if (event.key !== 'ArrowLeft' && event.key !== 'ArrowRight') return
      event.preventDefault()
      if (event.key === 'ArrowLeft') api?.scrollPrev()
      else api?.scrollNext()
    }}>
    <CarouselContent>
      {items.map((item, i) => <CarouselItem key={i} inert={i !== index} aria-label={`${i + 1} / ${items.length}`}>{item}</CarouselItem>)}
    </CarouselContent>
    {items.length > 1 && <div className="flex items-center justify-center gap-3">
      <CarouselPrevious type="button" data-slide-nav aria-label="上一项" className="static translate-y-0"/>
      <span aria-live="polite" className="text-sm text-muted-foreground tabular-nums">{index + 1} / {items.length}</span>
      <CarouselNext type="button" data-slide-nav aria-label="下一项" className="static translate-y-0"/>
    </div>}
  </Carousel>
}

type Link = { label: string; href: string }

/** 站点导航支持一级链接和二级分组。href 由宿主提供可信地址。 */
export function ENavigationMenu({ items, className, 'aria-label': label = '主导航' }: {
  items: readonly (Link | { label: string; children: readonly Link[] })[]
  className?: string
  'aria-label'?: string
}) {
  return <NavigationMenu aria-label={label} className={className}>
    <NavigationMenuList className="flex-wrap">
      {items.map(item => <NavigationMenuItem key={item.label}>
        {'children' in item ? <>
          <NavigationMenuTrigger>{item.label}</NavigationMenuTrigger>
          <NavigationMenuContent>
            <div className="grid min-w-40 gap-1">
              {item.children.map(child => <NavigationMenuLink key={child.href} href={child.href}>{child.label}</NavigationMenuLink>)}
            </div>
          </NavigationMenuContent>
        </> : <NavigationMenuLink href={item.href} className={navigationMenuTriggerStyle()}>{item.label}</NavigationMenuLink>}
      </NavigationMenuItem>)}
    </NavigationMenuList>
  </NavigationMenu>
}
