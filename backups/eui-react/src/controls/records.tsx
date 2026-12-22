import type { ReactNode } from 'react'
import { Download, Eye, Paperclip, X } from 'lucide-react'
import { escapeHtml } from '../../../eui/src/utils/escape'
import { cn } from '../cn'
import { Attachment, AttachmentMedia, AttachmentContent, AttachmentTitle, AttachmentDescription, AttachmentActions, AttachmentAction } from '../ui/attachment'
import { EBadge } from './display'
import { ETimeline } from './navigation'

/** 传入稳定文件标识，大小以字节为单位。仅在提供操作回调时显示对应按钮。 */
export function EAttachment<T extends { id: string | number; name: string; size?: number }>({
  files, onPreview, onDownload, onRemove, className,
}: {
  files: readonly T[]; onPreview?: (file: T) => void; onDownload?: (file: T) => void
  onRemove?: (file: T) => void; className?: string
}) {
  return <ul className={cn('grid gap-2', className)}>
    {files.map(file => <li key={file.id}>
      <Attachment className="w-full">
        <AttachmentMedia><Paperclip/></AttachmentMedia>
        <AttachmentContent>
          <AttachmentTitle>{file.name}</AttachmentTitle>
          {file.size != null && <AttachmentDescription>{file.size.toLocaleString()} B</AttachmentDescription>}
        </AttachmentContent>
        {(onPreview || onDownload || onRemove) && <AttachmentActions>
          {onPreview && <AttachmentAction type="button" aria-label={'预览 ' + file.name} onClick={() => onPreview(file)}><Eye /></AttachmentAction>}
          {onDownload && <AttachmentAction type="button" aria-label={'下载 ' + file.name} onClick={() => onDownload(file)}><Download /></AttachmentAction>}
          {onRemove && <AttachmentAction type="button" aria-label={'移除 ' + file.name} onClick={() => onRemove(file)}><X /></AttachmentAction>}
        </AttachmentActions>}
      </Attachment>
    </li>)}
  </ul>
}

const states = {
  pending: ['等待中', 'secondary'],
  running: ['进行中', 'info'],
  success: ['已完成', 'success'],
  warning: ['警告', 'warning'],
  error: ['失败', 'error'],
} as const

/** 步骤按输入顺序展示，耗时由业务方格式化。 */
export function ETrace({ items, className }: {
  items: readonly { id: string | number; title: string; status: keyof typeof states; detail?: ReactNode; duration?: string }[]
  className?: string
}) {
  return <ETimeline className={className} items={items.map(item => ({
    id: item.id,
    title: <div className="flex flex-wrap items-center gap-2">{item.title}
      <EBadge variant={states[item.status][1]}>{states[item.status][0]}</EBadge>
      {item.duration && <span className="text-xs text-muted-foreground">{item.duration}</span>}
    </div>,
    description: item.detail,
  }))} />
}

/** 可见水印只作标识，不代替内容访问控制。 */
export function EWatermark({ content, children, opacity = 0.12, rotate = -20, className }: {
  content: string; children: ReactNode; opacity?: number; rotate?: number; className?: string
}) {
  const image = `<svg xmlns="http://www.w3.org/2000/svg" width="220" height="120"><text x="110" y="60" text-anchor="middle" fill="#808080" font-family="sans-serif" font-size="16" transform="rotate(${Number(rotate)} 110 60)">${escapeHtml(content)}</text></svg>`
  const encoded = encodeURIComponent(image).replaceAll('(', '%28').replaceAll(')', '%29')
  return <div className={cn('relative isolate', className)}>
    {children}
    <div aria-hidden className="pointer-events-none absolute inset-0 z-10"
      style={{ opacity, backgroundImage: `url("data:image/svg+xml,${encoded}")` }} />
  </div>
}
