import { Briefcase, CircleDollarSign, Shield } from 'lucide-vue-next'

/** 分组只控制展开，子项保留原有深链接。 */
export const adminMenu = [
  { title: '运营管理', url: 'group-ops', icon: Briefcase, children: [
    { title: '数据概览', url: '/admin' },
    { title: '全站流量', url: '/admin/traffic' },
    { title: '用户管理', url: '/admin/users' },
    { title: '公告', url: '/admin/announcements' },
    { title: '实战教程', url: '/admin/tutorials' },
  ] },
  { title: '交易管理', url: 'group-trade', icon: CircleDollarSign, children: [
    { title: '支付查询', url: '/admin/payments' },
    { title: '开票申请', url: '/admin/invoices' },
    { title: '流量包', url: '/admin/traffic-packs' },
  ] },
  { title: '系统管理', url: 'group-system', icon: Shield, children: [
    { title: '配置中心', url: '/admin/system-config' },
    { title: '因子管理', url: '/admin/factor-groups' },
    { title: '因子运营', url: '/admin/factor-operations' },
    { title: '缓存清理', url: '/admin/caches' },
  ] },
]

function table(labels: Record<string, string>, rows: Record<string, string>[]) {
  return { columns: Object.entries(labels).map(([key, label]) => ({ key, label })), rows }
}

const users = ['lin', 'alex', 'chen', 'mira', 'yan', 'liang', 'kai', 'yu', 'frank', 'helen', 'ming', 'zhao'].map((name, i) => ({
  id: '00000000-0000-4000-8000-' + String(i + 1).padStart(12, '0'),
  name, email: name + '@example.com', created: '2026-12-' + (18 - i).toString().padStart(2, '0'),
  role: i === 0 ? '管理员' : '用户', status: i === 4 ? '已禁用' : '正常',
  quota: i % 3 ? '500 MB' : '1 GB', extra: i % 4 ? '0 B' : '10 GB',
}))
const usage = users.map(({ name, email }, i) => ({
  name, email, requests: String(273 - i * 19), failed: String(i % 3), bytes: (248 - i * 21) + ' MB',
}))
const factors = ['量价动量', '基本面精选', '波动率', '资金流向'].map((name, i) => ({
  id: String(i + 1), name, count: String(86 - i * 13), time: '18:00', price: i ? '¥ 99.00' : '免费',
}))

/** 预览使用固定示例日期，各时间窗口切换时共用同一批记录。 */
export const dailyActivity = table(
  { date: '日期', active: '活跃', joined: '其中当日注册', requests: '请求', failed: '失败', usage: '实扣' },
  Array.from({ length: 90 }, (_, i) => ({
    date: new Date(Date.UTC(2026, 11, 19 - i)).toISOString().slice(0, 10),
    active: String(328 - i * 37 % 83), joined: String(18 - i * 7 % 15),
    requests: (36528 - i * 817 % 9000).toLocaleString('en-US'), failed: String(12 - i % 9),
    usage: (48.6 - i * 5 % 21).toFixed(1) + ' GB',
  })),
)

/** 各管理视图的本地展示数据，不含真实用户或订单。 */
export const tables: Record<string, ReturnType<typeof table>> = {
  '/admin/invoices': table({ created: '申请时间', order: '订单号', name: '抬头', amount: '金额', email: '接收邮箱', status: '状态' },
    users.slice(0, 2).map(({ created, email }, i) => ({
      created, order: 'AQ' + created.replaceAll('-', '') + '0132', name: i ? '个人' : '示例科技有限公司',
      amount: i ? '¥ 19.00' : '¥ 99.00', email, status: i ? '待开票' : '已开票',
    }))),
  '/admin/users': table({ name: '用户名', email: '邮箱', created: '注册日期', role: '角色', status: '状态', quota: '每日流量', extra: '扩容包' }, users),
  '/admin/active-users': table({ name: '用户名', email: '邮箱', requests: '请求', failed: '失败', bytes: '实扣' }, usage),
  '/admin/traffic': table({ name: '用户名', email: '邮箱', requests: '请求', failed: '失败', bytes: '出站流量' }, usage),
  '/admin/tutorials': table({ name: '标题', category: '分类', date: '更新时间', status: '状态' }, [
    { name: '使用 Python 获取第一份因子数据', category: '快速入门', link: 'https://example.com/tutorials/python', date: '2026-12-18', status: '已发布' },
    { name: '构建多因子选股策略', category: '策略研究', link: 'https://example.com/tutorials/strategy', date: '2026-12-14', status: '已发布' },
  ]),
  '/admin/payments': table({ order: '订单号', name: '用户名', product: '商品', amount: '支付金额', date: '支付时间', status: '状态' },
    users.map(({ name, created }, i) => ({ name, order: 'AQ' + created.replaceAll('-', '') + '0132', product: i % 2 ? '扩容包 10 GB' : '基本面精选 · 月付', amount: i % 2 ? '¥ 19.00' : '¥ 99.00', date: created + ' 14:28', status: i === 2 ? '已退款' : '已支付' }))),
  '/admin/factor-groups': table({ name: '分组名称', count: '因子数量', time: '每日最早开放时间', price: '月付' }, factors),
  '/admin/factor-catalog': table({ name: '因子名称', group: '分组', source: '来源', range: '数据范围' },
    factors.map(({ name }, i) => ({ name: ['momentum_20', 'pe_ttm', 'volatility_60', 'net_inflow'][i], group: name, source: 'AI Quant', range: '2015-01-05 至 2026-12-18' }))),
  '/admin/factor-operations': table({ name: '产品包', count: '因子', subscribers: '订阅人数', trials: '试用人数', amount: '销售额', rate: '转化率' },
    factors.map(({ name, count }, i) => ({ name, count, subscribers: String(268 - i * 48), trials: String(144 - i * 23), amount: i ? '¥ ' + (248 - i * 48) * 99 : '—', rate: i ? (45 - i * 6) + '%' : '—' }))),
  '/admin/caches': table({ name: '缓存名称', scope: '清理范围', count: '缓存数量' }, [
    { name: '因子目录', scope: '全部因子元数据', count: '268' },
    { name: '产品包列表', scope: '上架产品包', count: '4' },
  ]),
}

/** 只在本地样例中解析管理员详情路径，未知标识保留空态。 */
export function adminDetail(path: string, source = tables) {
  const user = path.match(/^\/admin\/users\/([^/]+)(\/usage)?$/)
  if (user) return { title: user[2] ? '流量明细' : '售后明细', row: source['/admin/users'].rows.find(row => row.id === user[1]) }
  const group = path.match(/^\/admin\/factor-groups\/(\d+)$/)
  if (group) return { title: '分配因子', row: source['/admin/factor-groups'].rows.find(row => row.id === group[1]) }
}
