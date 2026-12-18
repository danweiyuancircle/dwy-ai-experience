import { EStatCard } from '@dwydev/eui-react/admin'

export default function EStatCardDemo() {
  return <div className="w-full max-w-sm">
    <EStatCard label="在用因子" value={128} change={6.7}
      summary="本月新增 8 个因子" description="统计已发布且未停用的因子" />
  </div>
}
