import { useState } from 'react'
import { EScrollArea, EInfiniteScroll } from '@dwydev/eui-react'

export default function EInfiniteScrollDemo() {
  const [count, setCount] = useState(10)
  return <EScrollArea className="h-56 w-full max-w-sm rounded-lg border">
    <EInfiniteScroll hasMore={count < 40} onLoadMore={() => setCount(n => Math.min(n+10,40))}>
      {Array.from({length:count}, (_,i) => <p key={i} className="p-3 text-sm">版画编号 FP-{i+1}</p>)}
    </EInfiniteScroll>
  </EScrollArea>
}
