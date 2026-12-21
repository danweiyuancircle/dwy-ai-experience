import { useState } from 'react'
import {
  EBadge, EButton, EConfirmDialog, EDrawer, EDropdown, EForm, EInput, ESelect, ESheet, ETabs,
  type ETableColumn,
} from '@dwydev/eui-react'
import { EPageTable } from '@dwydev/eui-react/admin'
import { CircleCheck, CircleDashed, EllipsisVertical, Plus, Star } from '@dwydev/eui-react/icons'

// dashboard-01 的运营任务示例。各视图独立存放任务，所有编辑仅在当前页面生效。
const views = ['日常运营', '风控复核', '账户服务', '内容管理']
const names = [
  ['因子目录复核', '订单对账', '公告审核', '策略回测抽检', '积分流水核对', '会员续费核验', '订阅到期提醒', '行情数据质检', '算力配额复核', '日报校验', '异常订单回访', '因子入库抽查', '渠道统计核对', '赠送额度清点', '组合报告校验', '策略模板复查', '新客反馈整理', '邀请活动核对', '额度结算', '开票资料复核', '数据源巡检'],
  ['异常交易复核', '风险预警检查', '访问审计'],
  ['企业账户认证', '团队成员检查', '账户申诉复核', '权限到期提醒'],
  ['版本公告审核', '帮助文档复查'],
]
const types = ['因子管理', '交易管理', '内容管理', '策略管理', '账户服务', '运营巡检', '风控复核']
const statuses = ['进行中', '已完成', '未开始']
const reviewers = ['林晓', '陈默', '周雨', '待分配']
const options = (values: string[]) => values.map(value => ({value, label: value}))
const initialRows = names.flatMap((group, tab) => group.map((header, i) => ({
  id: tab + '-' + i, tab: views[tab]!, header, type: tab ? views[tab]! : types[Math.min(i, 5)]!,
  status: statuses[i % 3]!, target: String(18 + i), limit: String(5 + i), reviewer: reviewers[i % 4]!, favorite: false,
})))
type Task = typeof initialRows[number]

/** 支持由后台的快速创建入口控制同一个新增抽屉。 */
export function ETasks({createOpen, onCreateOpenChange}: {
  createOpen?: boolean
  onCreateOpenChange?: (open: boolean) => void
}) {
  const [view, setView] = useState(views[0]!)
  const [rows, setRows] = useState(initialRows)
  const [editing, setEditing] = useState<Task>()
  const [removing, setRemoving] = useState<Task>()
  const [creating, setCreating] = useState(false)
  const create = createOpen ?? creating
  const toggleCreate = (open: boolean) => {
    if (createOpen === undefined) setCreating(open)
    onCreateOpenChange?.(open)
  }
  const update = (item: Task, values: Partial<Task>) =>
    setRows(old => old.map(row => row.id === item.id ? {...row, ...values} : row))
  const copy = (item: Task) => {
    const duplicate = {...item, id: crypto.randomUUID(), header: item.header + ' 副本'}
    setRows(old => old.flatMap(row => row.id === item.id ? [row, duplicate] : [row]))
  }
  const columns: ETableColumn<Task>[] = [
    {key: 'header', title: '任务', render: task =>
      <EButton variant="link" className="h-8 max-w-64 px-0 text-foreground" onClick={() => setEditing(task)}>
        {task.favorite && <Star className="fill-current"/>}<span className="truncate">{task.header}</span>
      </EButton>},
    {key: 'type', title: '类型', render: task => <EBadge variant="outline" className="text-muted-foreground">{task.type}</EBadge>},
    {key: 'status', title: '状态', render: task =>
      <EBadge variant="outline" className="text-muted-foreground">
        {task.status === '已完成' ? <CircleCheck className="text-emerald-500"/> : <CircleDashed/>}{task.status}
      </EBadge>},
    ...(['target', 'limit'] as const).map(key => ({
      key, title: key === 'target' ? '目标量' : '待复核', className: 'text-right',
      render: (task: Task) => <EInput type="text" inputMode="numeric" aria-label={task.header + (key === 'target' ? '目标量' : '待复核')}
        className="ml-auto h-8 w-16 border-transparent bg-transparent text-right shadow-none hover:border-input dark:bg-transparent"
        value={task[key]} onChange={event => {
          const value = event.currentTarget.value
          if (/^\d*$/.test(value)) update(task, {[key]: value})
        }}/>,
    })),
    {key: 'reviewer', title: '审核人', render: task => task.reviewer === '待分配'
      ? <ESelect aria-label={task.header + '审核人'} size="sm" placeholder="分配审核人" className="w-32"
          options={options(reviewers.slice(0,-1))} onChange={reviewer => update(task, {reviewer})}/>
      : task.reviewer},
    {key: 'actions', title: <span className="sr-only">操作</span>, className: 'w-10', render: task =>
      <EDropdown trigger={<EButton variant="ghost" size="icon-sm" aria-label={task.header + '操作'}><EllipsisVertical/></EButton>}
        items={[
          {label:'编辑', onSelect: () => setEditing(task)},
          {label:'创建副本', onSelect: () => copy(task)},
          {label:task.favorite ? '取消收藏' : '收藏', onSelect: () => update(task, {favorite: !task.favorite})},
          {label:'删除', destructive:true, onSelect: () => setRemoving(task)},
        ]}/>},
  ]
  const tabs = views.map((value, i) => ({
    value, label: <>{value}{(i === 1 || i === 2) && <EBadge variant="secondary" className="size-5 rounded-full">{rows.filter(row => row.tab === value).length}</EBadge>}</>,
  }))
  const Panel = window.matchMedia('(max-width: 767px)').matches ? EDrawer : ESheet
  const close = () => { setEditing(undefined); toggleCreate(false) }
  const numeric = (value: string) => /^\d+$/.test(value) ? undefined : '请输入非负整数'
  return <section aria-label="运营任务" className="min-w-0 px-4 lg:px-6">
    <EPageTable key={view} data={rows.filter(row => row.tab === view)} rowKey="id" columns={columns} selectable
      onReorder={next => setRows(old => [...old.filter(row => row.tab !== view), ...next])}
      toolbar={<>
        <ETabs aria-label="任务视图" className="hidden @4xl/main:flex" items={tabs} value={view} onChange={setView}/>
        <div className="@4xl/main:hidden"><ESelect aria-label="任务视图" size="sm" value={view} className="w-28"
          options={options(views)} onChange={setView}/></div>
      </>}
      actions={<EButton variant="outline" size="sm" aria-label="添加任务" onClick={() => toggleCreate(true)}>
        <Plus/><span className="hidden lg:inline">添加任务</span>
      </EButton>}/>
    <Panel title={editing?.header ?? '添加任务'} open={create || !!editing} onOpenChange={open => { if (!open) close() }}
      description={'编辑「' + view + '」的任务信息，修改仅保留在当前页面。'}>
      <EForm key={editing?.id ?? 'new'} fields={[
        {name:'header', label:'任务', required:true},
        {name:'type', label:'类型', type:'select', options:options(types)},
        {name:'status', label:'状态', type:'select', options:options(statuses)},
        {name:'target', label:'目标量', type:'number', required:true, validate:numeric},
        {name:'limit', label:'待复核', type:'number', required:true, validate:numeric},
        {name:'reviewer', label:'审核人', type:'select', options:options(reviewers)},
      ]} initialValues={{
        header: editing?.header ?? '', type: editing?.type ?? '运营巡检', status: editing?.status ?? '未开始',
        target: editing?.target ?? '0', limit: editing?.limit ?? '0', reviewer: editing?.reviewer ?? '待分配',
      }} onSubmit={values => {
        const fields = {header:values.header!.trim(), type:values.type!, status:values.status!, target:values.target!, limit:values.limit!, reviewer:values.reviewer!}
        if (editing) update(editing, fields)
        else {
          const task = {...fields, tab:view, id:crypto.randomUUID(), favorite:false}
          setRows(old => [task, ...old])
        }
        close()
      }}/>
      <EButton variant="outline" className="mt-2 w-full" onClick={close}>取消</EButton>
    </Panel>
    <EConfirmDialog title="删除任务" description={'确认删除「' + removing?.header + '」？'} destructive confirmText="删除"
      open={!!removing} onOpenChange={open => { if (!open) setRemoving(undefined) }}
      onConfirm={() => setRows(old => old.filter(row => row.id !== removing?.id))}/>
  </section>
}
