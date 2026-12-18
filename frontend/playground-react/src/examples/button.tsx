import { useState } from 'react'
import { EButton } from '@dwydev/eui-react'

export default function EButtonDemo() {
  const [busy, setBusy] = useState(false)
  return <div className="flex flex-wrap items-center justify-center gap-3">
    <EButton loading={busy} onClick={() => setBusy(true)}>开始预览</EButton>
    <EButton variant="outline" onClick={() => setBusy(false)}>停止预览</EButton>
    <EButton asChild variant="link"><a href="#studio">返回画廊</a></EButton>
  </div>
}
