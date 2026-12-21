import { EScrollArea } from '@dwydev/eui-react'

export default function EScrollAreaDemo() {
  return <EScrollArea className="h-56 w-full max-w-sm rounded-lg border">
      {Array.from({length:24}, (_,i) => <p key={i} className="p-3 text-sm">版画编号 FP-{i+1}</p>)}
  </EScrollArea>
}
