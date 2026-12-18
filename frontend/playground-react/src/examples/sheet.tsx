import { ESheet, EButton } from '@dwydev/eui-react'

export default function ESheetDemo() {
  return <ESheet title="配送说明" trigger={<EButton variant="outline">侧栏</EButton>}>三个工作日内寄出。</ESheet>
}
