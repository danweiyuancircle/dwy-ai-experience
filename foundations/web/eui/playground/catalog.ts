import type { Component } from 'vue'
import { entries } from './preview/library.ts'
import { kitExamples } from './kit/index.ts'
import { visualExamples } from './visual/index.ts'
import { extraExamples } from './extra/index.ts'
import { Blocks, Bot, ChartColumn, LayoutDashboard, PanelsTopLeft, Palette, Shapes, Wrench, Component as ComponentIcon } from 'lucide-vue-next'

/** 同一份清单驱动 AI 示例的路由、搜索和按需加载。 */
export const aiExamples = [
  { load: () => import('./ai/Chat.vue'), source: () => import('./ai/Chat.vue?raw'), items: [
    ['Conversation', '消息滚动', 'Chat · 自动跟随与返回最新消息'],
    ['Message', '消息气泡', '切换角色与消息操作'],
    ['PromptInput', '提示词输入', 'Prompt Input · 发送、换行与停止'],
    ['Attachment', '附件', '文件状态与移除'],
    ['CodeBlock', '代码块', '行号、换行与复制'],
  ] },
  { load: () => import('./ai/Interaction.vue'), source: () => import('./ai/Interaction.vue?raw'), items: [
    ['ModelSelector', '模型选择', '选择模型与推理强度'],
    ['Suggestion', '推荐问题', '选择快捷提问'],
    ['Sources', '引用来源', '展开来源列表'],
    ['InlineCitation', '行内引用', '在正文中预览来源'],
    ['Context', '上下文', '查看上下文用量'],
    ['Confirmation', '操作确认', '允许或拒绝工具请求'],
  ] },
  { load: () => import('./ai/Progress.vue'), source: () => import('./ai/Progress.vue?raw'), items: [
    ['Reasoning', '推理摘要', '展开摘要与模拟流式生成'],
    ['ChainOfThought', '执行步骤', 'Chain of Thought · 展开步骤摘要'],
    ['Plan', '计划', '查看计划与执行进度'],
    ['Queue', '任务队列', '查看待办与已完成事项'],
    ['Task', '任务', '展开任务详情'],
    ['Subagent', '子代理', '查看工具调用和运行结果'],
  ] },
  { load: () => import('./ai/Developer.vue'), source: () => import('./ai/Developer.vue?raw'), items: [
    ['Tool', '工具调用', '查看输入和输出'],
    ['Checkpoint', '检查点', '恢复到指定位置'],
    ['FileTree', '文件树', '展开文件夹、选择文件'],
    ['Terminal', '终端', '查看命令与输出'],
    ['StackTrace', '错误堆栈', '查看错误与调用位置'],
    ['TestResults', '测试结果', '展开测试套件与失败详情'],
  ] },
].flatMap(({ load, source, items }) => items.map(([suffix, title, description]) => ({
  load, source, title, description, names: 'EAI' + suffix, suffix: 'EAI' + suffix, url: '#/play/ai/EAI' + suffix,
})))

/** 页面模板按路由加载已有示例，不加入基础组件注册表。 */
export const pageTemplates = [
  { title: '标准列表', key: 'list', description: '查询、表格与固定分页', load: () => import('./EBizAdmin.vue'), source: () => import('./EBizAdmin.vue?raw'), props: { listOnly: true } },
  { title: '统计明细', key: 'report', description: '筛选、紧凑汇总与明细表格', load: () => import('./EBizRecords.vue'), source: () => import('./EBizRecords.vue?raw'), props: { mode: 'report' } },
  { title: '网格列表', key: 'grid', description: '查询后切换网格和列表', load: () => import('./EGridList.vue'), source: () => import('./EGridList.vue?raw') },
  { title: '数据概览', key: 'overview', description: '指标、趋势与每日明细', load: () => import('../cloud/admin/EOverview.vue'), source: () => import('../cloud/admin/EOverview.vue?raw') },
  { title: '对象详情', key: 'detail', description: '返回、对象信息与分区', load: () => import('./EBizRecords.vue'), source: () => import('./EBizRecords.vue?raw'), props: { mode: 'detail' } },
  { title: '设置表单', key: 'settings', description: '分组、校验、保存与取消', load: () => import('./ESettingsForm.vue'), source: () => import('./ESettingsForm.vue?raw') },
].map(item => ({ ...item, url: '#/play/templates/' + item.key, names: '页面模板' }))

/** 目录、搜索及侧栏共用同一批地址。系统示例沿用 Cloud 原有链接。 */
interface Example {
  title: string
  suffix?: string
  description: string
  names: string
  url: string
  load?: () => Promise<{ default: Component }>
  source?: () => Promise<{ default: string }>
  props?: object
}

export const groups: { title: string; icon: Component; url: string; children: Example[] }[] = [
  { title: '主题样式设计', icon: Palette, url: 'design', children: [
    { title: '主题配色', url: '#/play/theme', description: '语义色、明暗模式与控件效果', names: '颜色 Tokens Color' },
    { title: '字体排版', url: '#/play/typography', description: '标题、正文与辅助文字', names: 'Typography' },
    { title: '间距与圆角', url: '#/play/spacing', description: '布局间距和圆角尺寸', names: 'Spacing Radius' },
  ] },
  { title: '基础组件', icon: Shapes, url: 'components', children: [
    { title: '组件概览', url: '#/play/components', description: '浏览全部形态与属性调试', names: '交互调试' },
    ...entries.map(item => ({
      title: item.label, suffix: item.name, url: '#/play/components/' + item.name, description: item.name, names: item.group,
    })),
    { title: '基础与展示', url: '#/play/basic', description: '按钮、卡片、标签页与分段单选', names: 'EButton EBadge ECard EAvatar EAccordion EPanel ETabs ESegmented ELabel ESeparator ETooltip EPopover EDropdown' },
    { title: '表单与输入', url: '#/play/forms', description: '表单校验、选择器、日期与自动补全', names: 'EForm EFormItem EInput ESelect EAutocomplete ESwitch ECheckbox ETextarea ENumberField EDatePicker ETimePicker' },
    { title: '反馈与浮层', url: '#/play/feedback', description: '提示、对话框、抽屉与加载状态', names: 'EAlert EDialog ESheet EConfirmDialog EFormDialog EProgress ESpinner ESkeleton' },
    { title: '数据表格', url: '#/play/data', description: '本地搜索、自定义列与分页', names: 'EDataTable ETable EPagination EExpandableText EEmpty' },
  ] },
  { title: 'AI 组件', icon: Bot, url: 'ai', children: [
    { title: 'AI 组件概览', url: '#/play/ai/catalog', description: '浏览全部 AI 组件与对话示例', names: 'AI 目录' },
    { title: 'AI 综合对话', url: '#/play/ai', description: '连续对话、附件与流式回复', names: 'AI 对话' },
    ...aiExamples,
  ] },
  { title: '业务基础组件', icon: Blocks, url: 'business', children: [
    { title: '业务组件概览', url: '#/play/business/catalog', description: '了解各类业务组件的用途，体验完整管理后台', names: '业务概览' },
    { title: '账户与认证', url: '#/play/auth', description: '登录、注册、密码与密钥', names: 'EAuthCapabilities EPasswordFields EAccountLogin ERegisterPage EPasswordResetPage EAccountSettings EApiKeyPage EAdminAiKeyCard' },
    { title: '后台列表', url: '#/play/admin', description: '统计卡、查询、分页、行操作与侧边速览', names: 'EPageTable ERecordPreview ERecordActions ERecordProfile EListToolbar EStatCard EMetricGrid EStatusBadge ERecordCode 动态补位' },
    { title: '记录与详情', url: '#/play/records', description: '日期筛选、指标看板、长文本阅读、详情与重试', names: 'EAdminPageHeader ERecordBoard ERecordPeriod EListToolbar ERecordSearch ERecordMetric ERecordProfile ERecordCode ERequestFeedback EStatusBadge EDataOverview EMetricGrid EChartCard' },
    { title: '配置中心', url: '#/play/management', description: '按分组查看和编辑系统配置', names: 'EConfigCenterPage EConfigFieldControl 字段编辑' },
    { title: '公告管理', url: '#/play/announcements', description: '新建、编辑和下架公告', names: 'EAnnouncementManager ERecordActions 新增 删除 增删改查 CRUD' },
    { title: '支付与订单', url: '#/play/payment', description: '收银台、支付状态与取消订单', names: 'EPaymentCashier EPaymentDialog' },
  ] },
  { title: '工具库', icon: Wrench, url: 'kit', children: kitExamples },
  { title: '图表与动效', icon: ChartColumn, url: 'visual', children: visualExamples.map(item => ({ ...item, suffix: item.names })) },
  { title: '扩展组件', icon: ComponentIcon, url: 'extra', children: [
    ...extraExamples,
    { title: '后台框架与登录', description: '独立体验侧栏导航、面包屑和只读登录页', names: 'EAdminShell EAdminBreadcrumb EAdminPageHero EAdminPageHeader EAdminLogin',
      url: '#/play/extra/shell', load: () => import('./extra/EShellExample.vue'), source: () => import('./extra/EShellExample.vue?raw') },
  ] },
  { title: '后台模板', icon: PanelsTopLeft, url: 'templates', children: pageTemplates },
]

/** 系统演示独立打开，保留组件页的浏览状态。 */
export const systems = {
  title: '系统演示', url: 'systems', icon: LayoutDashboard, children: [
    { title: '管理后台', url: '#/admin', description: '数据概览、用户管理、流量与运营', names: 'EAdminLayout EAppSidebar' },
    { title: '用户控制台', url: '#/dashboard', description: '因子列表、用量、订单与个人设置', names: 'EAdminLayout' },
    { title: '产品官网', url: '#/', description: '首页、价格、实战教程与 SDK 文档', names: 'QuantZone' },
  ],
}

/** 只返回包含匹配项的分组。 */
export function searchGroups(query: string) {
  const term = query.trim().toLowerCase()
  const catalog = term ? [...groups, systems] : groups
  return catalog.map(group => ({
    ...group,
    children: group.children.filter(item =>
      [group.title, item.title, item.description, item.names, item.url].join(' ').toLowerCase().includes(term)),
  })).filter(group => group.children.length)
}

const pages = groups.flatMap(group => group.children)

/** 不同公开入口可能有同名实现，示例只关联实际演示的入口。 */
export function exampleUrl(path: string, name: string) {
  if (name === 'EPageTable') return '#/play/templates/list'
  if (['EConfigCenterPage', 'EAnnouncementManager', 'EConfigFieldControl'].includes(name) && path !== '@dwydev/eui/management') return
  if (path === '@dwydev/eui/admin' && name === 'EAdminPageHeader') return '#/play/extra/shell'
  if (path === '@dwydev/eui/shell' && name === 'EAdminPageHero') return
  return pages.find(item => item.description === name || item.names.split(/\s+/).includes(name))?.url
}
