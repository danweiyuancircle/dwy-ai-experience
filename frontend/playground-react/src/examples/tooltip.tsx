import { ETooltip, EButton } from '@dwydev/eui-react'

export default function ETooltipDemo() {
  return <ETooltip content="返回画廊商店">
    <EButton asChild variant="outline"><a href="#studio">画廊</a></EButton>
  </ETooltip>
}
