import { EPageTable } from '@dwydev/eui-react/admin'

const users = Array.from({length: 24}, (_, id) => ({
  id,
  name: '研究员 ' + (id + 1),
  email: 'user' + (id + 1) + '@example.org',
  group: ['动量', '风险', '流动性'][id % 3],
  factors: 32 - id,
}))

export default function EPageTableDemo() {
  return <div className="w-full min-w-0">
    <EPageTable rowKey="id" data={users} selectable toolbar="研究团队"
      columns={[
        { key: 'name', title: '用户', render: user => <div>
          <div className="font-medium">{user.name}</div>
          <div className="text-xs text-muted-foreground">{user.email}</div>
        </div> },
        { key: 'group', title: '因子分组' },
        { key: 'factors', title: '因子数量', sortable: true },
      ]} />
  </div>
}
