/** 同一条记录同时驱动管理系统目录、组件文档和 Demo Admin 内的集成入口。 */
export interface AdminExample {
  group: string
  view: string
  preview: string
  components: Record<string, [title: string, usage: string]>
}

/** view 对应真实页面组件，preview 保留可独立访问的后台地址。 */
export const adminExamples: AdminExample[] = [
  {
    group: '成员管理', view: 'EMembers', preview: '/admin/ops/members',
    components: {
      EAdvancedFilter: ['高级筛选', 'fields 定义字段，v-model 仅在应用和重置时更新。多行同时满足，presets 提供已存方案，save 交由页面保存。'],
      EBatchActionBar: ['批量操作', '勾选表格后显示，与 EPageTable 的 selectedKeys 共用 v-model。默认插槽提供 keys，取消选择会清空。'],
      EColumnSettings: ['列设置', 'columns 提供原始列，v-model 绑定当前列。可隐藏、上下移动、固定到左侧和恢复默认。'],
      EActivityLog: ['操作记录', 'items 传入 id、actor、time、action，可选 before 和 after。调整成员部门后查看差异。'],
      EWorkspaceSwitcher: ['工作空间切换', 'options 提供 label、value 和 disabled。v-model 绑定当前空间标识，宿主负责切换数据。'],
    },
  },
  {
    group: '数据导入', view: 'EImport', preview: '/admin/ops/import',
    components: {
      EImportWizard: ['导入向导', 'v-model:step 控制 1–4 步。默认插槽展示当前内容，summary 放汇总。ready 允许前进，busy 锁定操作，监听 submit、cancel。成功后由页面进入第 4 步。'],
    },
  },
  {
    group: '框架与导航', view: 'AdminDemoHost', preview: '/admin/ops/users',
    components: {
      EAdminShell: ['管理框架', '通过 createAdminShell 传入菜单和标题，使用 header-extra 放置用户菜单。试试折叠侧栏和切换路由。'],
      EAdminPageHero: ['路由页头', 'enabled 开启后使用路由 meta.title、description 和 breadcrumb。子页面无需再重复标题。'],
      EAdminPageHeader: ['页面标题', 'title 作为主标题，description 可选。独立页面可直接使用，管理框架由 EAdminPageHero 负责渲染。'],
      EAdminBreadcrumb: ['面包屑', 'items 按层级传入 label 和可选的 to。切换运营子页面，观察路径随路由改变。'],
    },
  },
  {
    group: '列表与操作', view: 'AdminUsersDemo', preview: '/admin/ops/users',
    components: {
      EListToolbar: ['查询与筛选', 'v-model 绑定关键词，v-model:filter 绑定单选值，options 提供选项。附加条件放 filters 插槽，右侧操作放 EPageTable 的 actions。'],
      ERecordSearch: ['关键词查询', '传入 placeholder 和 maxlength。回车、点击查询或清空后触发 search，避免监听 clear 重复请求。'],
      EPageTable: ['分页表格', 'columns 和 data 定义当前页。page、pageSize 和 total 控制分页，监听 update:page 和 update:pageSize。试试翻页和空结果。'],
      ERecordProfile: ['记录详情', '点击“返回用户列表”可切换记录，再点姓名查看详情。传入 title、backLabel，监听 back。meta、description、actions 分别放身份、说明和操作。'],
    },
  },
  {
    group: '概览与指标', view: 'EDashboard', preview: '/admin/dashboard',
    components: {
      EDataOverview: ['数据概览', '根据任务传入 metrics、sections、links 和 note，空分区自动省略。点击用户总数进入用户列表。'],
      EMetricSection: ['指标分组', '传入 title，在默认插槽组合 EMetricGrid。仅为同一统计口径的指标分组。'],
      EMetricGrid: ['响应式栅格', 'columns 可选 2、3、5，默认 3。调整窗口宽度，观察栅格随可用内容宽度换行。'],
      EStatCard: ['统计卡片', 'title、value 负责标题和数值，传入 to 后才可跳转。对照用户总数与已启用两张卡片。'],
      EOverviewCard: ['概览卡片', '通过默认插槽提供内容，icon 插槽放图标，to 决定是否显示跳转入口。统计和快捷入口都使用这个外壳。'],
      EActionLinkCard: ['快捷入口', 'title、description 和 to 组成快捷操作。点击“个人设置”进入表单。'],
    },
  },
  {
    group: '图表与趋势', view: 'EAnalytics', preview: '/admin/quota',
    components: {
      EChartCard: ['图表容器', '传入 title 与可选 description，extra 插槽放周期切换。点击近 14 天，摘要和明细随图表更新。'],
      ESegmentedFilter: ['分段筛选', 'v-model 和 options 适用于少量固定档位。点击已选项不会清空。列表状态和较长条件优先使用下拉选择。'],
      ERecordMetric: ['摘要数值', '传入 label 和 value。仅需告警时使用 tone="danger"，同一周期的指标共用图表容器。'],
    },
  },
  {
    group: '记录与账期', view: 'ERecordScenario', preview: '/admin/ops/plans',
    components: {
      ERecordBoard: ['记录面板', 'notice、filters、summary 分别承载说明、筛选和汇总，默认插槽放明细。试试没有匹配数据的日期范围。'],
      ERecordPeriod: ['日期区间', '传入 presets、preset 和 range。监听 update:preset 与 update:range，在宿主计算闭区间并同步筛选。'],
      ERecordCode: ['编号', 'text 支持数字与字符串，缺失时显示 emptyText，默认是破折号。'],
      ERecordActions: ['行操作', '默认插槽提供 button 属性，绑定到 EButton。点击套餐名称查看详情，次要操作可通过 items 放入菜单。'],
    },
  },
  {
    group: '个人设置', view: 'ESettings', preview: '/admin/settings',
    components: {
      EAccountSummary: ['账号摘要', '传入 name、description、role 和可选 avatar。修改显示名称后，摘要和后台顶栏同步更新。'],
      ESettingsRow: ['设置行', 'label 和 description 描述设置，默认插槽放操作。修改名称可取消，开关按用户选择立即写入本地。'],
    },
  },
  {
    group: '配置中心', view: 'EConfigCenter', preview: '/admin/config',
    components: {
      EConfigFieldControl: ['配置字段', '直接编辑下方字段，在集成页点击“修改”体验分组保存。spec.kind 选择文本、整数、小数、开关、枚举、字节、时长或日期。字节换算由宿主提供，时长保存为秒。'],
    },
  },
  {
    group: '状态与反馈', view: 'EFeedbackDemo', preview: '/admin/feedback',
    components: {
      ERequestFeedback: ['加载与重试', 'loading 显示加载状态，error 传入可展示的错误。点击重新加载触发 retry，由宿主决定请求行为。'],
      EStatusBadge: ['状态徽章', 'tone 指定语义，label 由业务传入。状态同时提供文字说明，不单靠颜色区分。'],
    },
  },
]
