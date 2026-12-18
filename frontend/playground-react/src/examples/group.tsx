import { useState } from 'react'
import { EButtonGroup, EButton } from '@dwydev/eui-react'

export default function EButtonGroupDemo() {
  const [page, setPage] = useState(1)
  return <div className="grid gap-3 text-center">
    <EButtonGroup>
      <EButton variant="outline" disabled={page === 1} onClick={() => setPage(page - 1)}>上一张</EButton>
      <EButton variant="outline" disabled={page === 3} onClick={() => setPage(page + 1)}>下一张</EButton>
    </EButtonGroup>
    <span>版画 {page} / 3</span>
  </div>
}
