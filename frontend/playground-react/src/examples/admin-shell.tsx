import { useEffect, useState } from 'react'
import { EButton, EConfigProvider } from '@dwydev/eui-react'
import { EAdminPage, EAdminShell, EStatCard } from '@dwydev/eui-react/admin'
import '@dwydev/eui-react/theme'

/** 文档中打开完整后台，避免嵌套两套移动端导航。 */
export function EAdminShellPreview() {
  return <EButton asChild><a href="#admin">打开 AI Quanta 后台</a></EButton>
}

const items = [
  {key: 'factors', label: '因子目录', href: '#factors', count: 128},
  {key: 'groups', label: '因子分组', href: '#groups', count: 8},
]

export default function EAdminShellDemo() {
  const [hash, setHash] = useState(location.hash)
  useEffect(() => {
    const change = () => setHash(location.hash)
    window.addEventListener('hashchange', change)
    return () => window.removeEventListener('hashchange', change)
  }, [])
  const current = items.find(item => item.href === hash) ?? items[0]
  return <EConfigProvider>
    <EAdminShell brand="AI Quanta" title="研究工作台" activeKey={current.key}
      groups={[{ label: '因子研究', items }]}>
      <EAdminPage title={current.label}>
        <EStatCard label={current.label} value={current.count} description="示例数据" />
      </EAdminPage>
    </EAdminShell>
  </EConfigProvider>
}
