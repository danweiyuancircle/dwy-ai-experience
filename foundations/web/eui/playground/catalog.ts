import { entries } from './preview/library.ts'
import { Blocks, LayoutDashboard, Shapes } from 'lucide-vue-next'

/** 目录、搜索及侧栏共用同一批地址。系统示例沿用 Cloud 原有链接。 */
export const groups = [
  { title: '技术组件', icon: Shapes, url: 'technical', children: [
    { title: '组件概览', url: '#/play/components', description: '浏览全部基础组件和常用形态', names: '基础组件' },
    { title: '交互调试', url: '#/play/components/EButton', description: '逐项选择组件，调整形态与属性', names: '属性调试' },
  ] },
  { title: '组合示例', icon: Shapes, url: 'examples', children: [
    { title: '基础与展示', url: '#/play/basic', description: '按钮、徽标、卡片、头像与折叠面板', names: 'EButton EBadge ECard EAvatar EAccordion EPanel ETabs ELabel ESeparator ETooltip EPopover EDropdown' },
    { title: '表单与输入', url: '#/play/forms', description: '表单校验、选择器、日期与自动补全', names: 'EForm EFormItem EInput ESelect EAutocomplete ESwitch ECheckbox ETextarea ENumberField EDatePicker ETimePicker' },
    { title: '反馈与浮层', url: '#/play/feedback', description: '提示、对话框、抽屉与加载状态', names: 'EAlert EDialog ESheet EConfirmDialog EFormDialog EProgress ESpinner ESkeleton' },
    { title: '数据表格', url: '#/play/data', description: '本地搜索、自定义列与分页', names: 'EDataTable ETable EPagination EExpandableText EEmpty' },
  ] },
  { title: '业务组件', icon: Blocks, url: 'business', children: [
    { title: '账户与认证', url: '#/play/auth', description: '登录、注册、密码与密钥', names: 'EAuthCapabilities EPasswordFields EAccountLogin ERegisterPage EPasswordResetPage EAccountSettings EApiKeyPage EAdminAiKeyCard' },
    { title: '后台列表', url: '#/play/admin', description: '统计卡、查询、分页与侧边速览', names: 'EPageTable ERecordPreview ERecordActions ERecordProfile EListToolbar EStatCard EMetricGrid EStatusBadge ERecordCode' },
    { title: '记录与详情', url: '#/play/records', description: '日期筛选、指标看板、详情与重试', names: 'EAdminPageHeader ERecordBoard ERecordPeriod EListToolbar ERecordSearch ERecordMetric ERecordProfile ERecordCode ERecordEllipsis ERequestFeedback EStatusBadge EDataOverview EMetricGrid EChartCard' },
    { title: '配置与公告', url: '#/play/management', description: '配置中心、字段编辑与公告管理', names: 'EConfigCenterPage EConfigFieldControl EAnnouncementManager ERecordActions 新增 编辑 删除 增删改查 CRUD' },
    { title: '支付与订单', url: '#/play/payment', description: '收银台、支付状态与取消订单', names: 'EPaymentCashier EPaymentDialog ESegmentedFilter' },
  ] },
  { title: '系统示例', icon: LayoutDashboard, url: 'systems', children: [
    { title: '管理后台', url: '#/admin', description: '数据概览、用户管理、流量与运营', names: 'EAdminLayout EAppSidebar' },
    { title: '用户控制台', url: '#/dashboard', description: '因子列表、用量、订单与个人设置', names: 'EAdminLayout' },
    { title: '产品官网', url: '#/', description: '首页、价格、实战教程与 SDK 文档', names: 'QuantZone' },
  ] },
]

/** 只返回包含匹配项的分组。 */
export function searchGroups(query: string) {
  const term = query.trim().toLowerCase()
  const results = groups.map(group => ({
    ...group,
    children: group.children.filter(item =>
      [group.title, item.title, item.description, item.names].join(' ').toLowerCase().includes(term)),
  })).filter(group => group.children.length)
  if (term) {
    const matches = entries.filter(item => [item.name, item.label].some(value => value.toLowerCase().includes(term)))
    if (matches.length) results.unshift({ title: '基础组件', url: 'matches', icon: Shapes,
      children: matches.map(item => ({ title: item.label, description: item.name, names: item.name, url: '#/play/components/' + item.name })),
    })
  }
  return results
}
