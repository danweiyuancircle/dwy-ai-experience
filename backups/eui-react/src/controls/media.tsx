import { useState, type ReactNode, type ComponentProps } from 'react'
import { AspectRatio } from '../ui/aspect-ratio'
import { Collapsible, CollapsibleContent, CollapsibleTrigger } from '../ui/collapsible'
import { Input } from '../ui/input'
import { ChevronDown, Copy } from 'lucide-react'
import { copyText } from '../../../eui/src/kit/copy/core'
import { cn } from '../cn'
import { EButton, focus } from './inputs'

/** 子内容按指定宽高比自适应容器。 */
export function EAspectRatio({ ratio = 16 / 9, ...props }: ComponentProps<typeof AspectRatio>) {
  return <AspectRatio ratio={ratio} {...props} />
}

/** 加载错误时显示 fallback，更新 src 后重试。 */
export function EImage({ fallback, src, alt, onError, className, ...props }: Omit<ComponentProps<'img'>, 'alt'> & { alt: string; fallback?: ReactNode }) {
  const [failed, setFailed] = useState<string>()
  if (failed && failed === src && fallback != null) return <>{fallback}</>
  return <img loading="lazy" {...props} src={src} alt={alt} className={cn('h-full w-full object-cover', className)}
    onError={event => { setFailed(src); onError?.(event) }} onLoad={event => { setFailed(undefined); props.onLoad?.(event) }} />
}

/** 原生颜色控件，onChange 接收浏览器生成的色值。 */
export function EColorPicker({ className, onChange, ...props }: Omit<ComponentProps<'input'>, 'type' | 'onChange'> & { onChange?: (value: string) => void }) {
  return <Input type="color" {...props} onChange={event => onChange?.(event.target.value)}
    className={cn(focus, 'h-9 w-14 cursor-pointer rounded-md border bg-background px-1', className)} />
}

/** 单区折叠，title 为触发按钮内容。 */
export function ECollapsible({ title, children, ...props }: Omit<ComponentProps<typeof Collapsible>, 'title'> & { title: ReactNode }) {
  return <Collapsible {...props}>
    <CollapsibleTrigger className={cn(focus, 'flex w-full items-center justify-between gap-2 rounded-md py-2 text-sm font-medium data-[state=open]:[&>svg]:rotate-180')}>
      {title}<ChevronDown aria-hidden className="size-4 motion-safe:transition-transform" />
    </CollapsibleTrigger>
    <CollapsibleContent className="pt-2 text-sm">{children}</CollapsibleContent>
  </Collapsible>
}

/** 长文本按 Unicode 码点截断，短文本不显示展开操作。 */
export function EExpandableText({ text, maxLength = 100, className }: { text: string; maxLength?: number; className?: string }) {
  const [expanded, setExpanded] = useState(false)
  const chars = Array.from(text)
  const long = chars.length > maxLength
  return <span className={cn('whitespace-pre-wrap break-words text-sm', className)}>
    {expanded || !long ? text : chars.slice(0, maxLength).join('') + '…'}
    {long && <EButton variant="link" aria-expanded={expanded} className="h-auto px-1 py-0" onClick={() => setExpanded(!expanded)}>
      {expanded ? '收起' : '展开'}
    </EButton>}
  </span>
}

/** 仅展示纯文本代码。复制需要浏览器允许剪贴板写入。 */
export function ECodeBlock({ code, language, className }: { code: string; language?: string; className?: string }) {
  const [result, setResult] = useState<{ code: string; message: string }>()
  async function copy() {
    try {
      await copyText(code)
      setResult({ code, message: '已复制' })
    } catch (error) {
      if (error instanceof DOMException || error instanceof TypeError) {
        setResult({ code, message: '无法写入剪贴板，请手动复制' })
        return
      }
      throw error
    }
  }
  return <div className={cn('min-w-0 overflow-hidden rounded-lg border bg-muted/50', className)}>
    <div className="flex items-center gap-2 border-b px-3 py-1 text-xs text-muted-foreground">
      {language}
      <span role="status" className="ml-auto">{result?.code === code && result.message}</span>
      <EButton aria-label="复制代码" variant="ghost" size="icon-sm" onClick={copy}><Copy /></EButton>
    </div>
    <pre className="overflow-auto p-4 text-sm"><code>{code}</code></pre>
  </div>
}
