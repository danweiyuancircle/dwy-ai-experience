import { useState } from 'react'
import { EButton, EDescriptions } from '@dwydev/eui-react'
import { EAdminPage } from '@dwydev/eui-react/admin'

const groups = [
  {label: '动量', value: '过去 20 日收益率'},
  {label: '风险', value: '过去 60 日波动率'},
  {label: '流动性', value: '过去 10 日平均换手率'},
]

export default function EAdminPageDemo() {
  const [all, setAll] = useState(false)
  return <EAdminPage title="因子目录" description="按分组浏览示例因子"
    actions={<EButton variant="outline" onClick={() => setAll(!all)}>
      {all ? '只看动量' : '全部分组'}
    </EButton>}>
    <EDescriptions items={all ? groups : groups.slice(0, 1)} />
  </EAdminPage>
}
