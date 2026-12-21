import { EScrollArea, EAffix } from '@dwydev/eui-react'

export default function EAffixDemo() {
  return <EScrollArea className="h-56 w-full max-w-sm rounded-lg border">
    <EAffix offset={0}><h2 className="border-b bg-background p-3 text-sm">作品目录</h2></EAffix>
      {Array.from({length:24}, (_,i) => <p key={i} className="p-3 text-sm">版画编号 FP-{i+1}</p>)}
  </EScrollArea>
}
