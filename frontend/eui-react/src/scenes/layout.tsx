import { useEffect, useRef, useState, type ReactNode } from 'react'
import { ScrollArea } from '../ui/scroll-area'
import { ResizableHandle, ResizablePanel, ResizablePanelGroup } from '../ui/resizable'
import { EButton } from '../controls'
import { cn } from '../cn'

type LayoutProps = { children: ReactNode; className?: string }

/** 通过 className 设置高度。保留原生滚动与键盘操作。 */
export function EScrollArea({children, className, label = '滚动内容'}: LayoutProps & {label?: string}) {
  return <ScrollArea role="region" aria-label={label} className={className}>{children}</ScrollArea>
}

/** 在最近滚动容器内吸附，offset 按 CSS 像素计算。 */
export function EAffix({children, className, offset = 0, position = 'top'}: LayoutProps & {
  offset?: number
  position?: 'top' | 'bottom'
}) {
  return <div className={cn('sticky z-10 bg-background', className)} style={{[position]:offset}}>{children}</div>
}

/** 水平分栏，初始宽度以百分比表示。支持方向键调整，两侧最小 10%。 */
export function EResizable({first, second, defaultSize = 50, className}: {
  first: ReactNode
  second: ReactNode
  defaultSize?: number
  className?: string
}) {
  const size = Math.min(90, Math.max(10, defaultSize))
  return <ResizablePanelGroup orientation="horizontal" className={cn('rounded-md border', className)}>
    <ResizablePanel defaultSize={size + '%'} minSize="10%">{first}</ResizablePanel>
    <ResizableHandle withHandle aria-label="调整分栏宽度"/>
    <ResizablePanel defaultSize={100 - size + '%'} minSize="10%">{second}</ResizablePanel>
  </ResizablePanelGroup>
}

/** 尾部进入视区时加载下一页。应用负责追加数据、更新 hasMore 并返回请求 Promise。失败后仅手动重试。 */
export function EInfiniteScroll({children, className, hasMore, onLoadMore}: LayoutProps & {
  hasMore: boolean
  onLoadMore: () => Promise<void> | void
}) {
  const target = useRef<HTMLDivElement>(null)
  const pending = useRef(false)
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState('')
  async function load() {
    if (pending.current || !hasMore) return
    pending.current = true
    setLoading(true)
    setError('')
    try {
      await onLoadMore()
    } catch (reason) {
      setError(reason instanceof Error && reason.message ? reason.message : '加载失败')
    } finally {
      pending.current = false
      setLoading(false)
    }
  }
  const current = useRef(load)
  useEffect(() => { current.current = load })
  useEffect(() => {
    if (!hasMore || error || typeof IntersectionObserver === 'undefined') return
    const observer = new IntersectionObserver(entries => {
      if (entries.some(entry => entry.isIntersecting)) void current.current()
    })
    observer.observe(target.current!)
    return () => observer.disconnect()
  }, [hasMore, error])
  return <div className={className}>
    {children}
    {hasMore && <div ref={target} className="flex flex-col items-center gap-2 py-2">
      {error && <span role="alert" className="text-sm text-destructive">{error}</span>}
      <EButton variant="ghost" size="sm" loading={loading} onClick={load}>{error ? '重试' : '加载更多'}</EButton>
    </div>}
  </div>
}
