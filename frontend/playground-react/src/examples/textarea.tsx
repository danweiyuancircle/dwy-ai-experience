import { useState } from 'react'
import { ETextarea } from '@dwydev/eui-react'

export default function ETextareaDemo() {
  const [text, setText] = useState('')
  return <div className="grid w-full max-w-sm gap-3 text-sm">
    <label className="grid gap-2">创作说明
      <ETextarea maxLength={160} value={text} onChange={e => setText(e.target.value)} />
    </label>
    <span className="text-right text-muted-foreground">{text.length} / 160</span>
  </div>
}
