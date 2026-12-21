import { useState } from 'react'
import { EButton } from '@dwydev/eui-react'
import { EReveal } from '@dwydev/eui-react/motion'

export default function EMotionDemo() {
  const [run, setRun] = useState(0)
  return <div className="grid gap-4">
    <EReveal key={run}><div className="rounded-xl bg-muted p-8">Folio Press</div></EReveal>
    <EButton onClick={() => setRun(run+1)}>重新播放</EButton>
  </div>
}
