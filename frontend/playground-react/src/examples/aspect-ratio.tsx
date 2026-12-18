import { EAspectRatio } from '@dwydev/eui-react'

export default function EAspectRatioDemo() {
  return <div className="w-full max-w-sm"><EAspectRatio ratio={16/9}>
    <div className="grid h-full place-items-center rounded-xl bg-muted">16 : 9</div>
  </EAspectRatio></div>
}
