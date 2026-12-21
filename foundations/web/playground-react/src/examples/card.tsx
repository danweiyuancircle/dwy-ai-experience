import { useState } from 'react'
import { ECard, EAvatar, ESeparator, EButton } from '@dwydev/eui-react'

export default function ECardDemo() {
  const [follow, setFollow] = useState(false)
  return <ECard title="林悦" description="版画艺术家 · 杭州"
    footer={<EButton onClick={() => setFollow(!follow)}>{follow ? '取消关注' : '关注'}</EButton>}>
    <div className="grid gap-4"><EAvatar alt="林悦" fallback="林"/>
      <ESeparator /><p className="text-sm">用木刻记录江南的四季与日常。</p></div>
  </ECard>
}
