import { EProgress } from '@dwydev/eui-react'

export default function EProgressDemo() {
  return <div className="grid w-full max-w-sm gap-2">印刷进度 65%<EProgress aria-label="印刷进度" value={65}/></div>
}
