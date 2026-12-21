import { ELabel, EInput } from '@dwydev/eui-react'

export default function ELabelDemo() {
  return <div className="grid gap-2">
    <ELabel htmlFor="title">标题</ELabel>
    <EInput id="title"/>
  </div>
}
