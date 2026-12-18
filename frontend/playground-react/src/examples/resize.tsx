import { EResizable } from '@dwydev/eui-react'

export default function EResizeDemo() {
  return <EResizable className="h-40 w-full rounded-lg border" defaultSize={40}
    first={<div className="grid h-full place-items-center bg-muted">目录</div>}
    second={<div className="grid h-full place-items-center">作品</div>}/>
}
