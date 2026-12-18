import { EBadge } from '@dwydev/eui-react'

export default function EBadgeDemo() {
  return <div className="flex flex-wrap gap-2">
    <EBadge>已发布</EBadge>
    <EBadge variant="secondary">草稿</EBadge>
    <EBadge variant="outline">待审核</EBadge>
    <EBadge variant="destructive">已拒绝</EBadge>
  </div>
}
