# 前端页面组合规范

沿用项目现有 EConfigProvider、主题、明暗模式和设计 Token。切换主题后检查表格、弹层和图表。不要为单个页面复制主题或覆盖全局组件默认值。

## 先选页面，再选组件

在 EUI Playground 的业务基础组件中搜索「页面模板」。以下路径均为 Playground 的 hash 地址，示例数据只在当前页面生效。

| 页面模板 | 组合方式 | 交互与验收 |
| --- | --- | --- |
| 标准列表 `#/play/templates/list` | EPageTable + EListToolbar | 管理端独立列表默认分页，单页也显示。全量数据用 useLocalList，服务端分页直接绑定。查询放 #toolbar，全局操作放 #actions。提交条件后回首页，表身滚动时分页留在底部。 |
| 多视图列表 | ETabs + EPageTable | 同一页面内切换多个独立业务视图必须用 `ETabs`，禁止用一排 `EButton`、链接或分段选择器模拟标签。刷新等操作独立靠右，不能作为标签。状态、日期等同一数据集的筛选放在当前视图工具栏。窄屏标签单行横滑，表体滚动时保留标签和分页。 |
| 统计明细 `#/play/templates/report` | ERecordBoard + ERecordMetric + EPageTable | #filters 与 #actions 同行，窄屏换行。#notice 放说明，#summary 放紧凑汇总，默认插槽放明细。按同一查询范围更新。 |
| 网格列表 `#/play/templates/grid` | EListToolbar + EViewToggle + ECardGrid / ETable | 使用同一份结果。切换视图保留条件、排序和分页，空结果可重新查询。 |
| 数据概览 `#/play/templates/overview` | EMetricGrid + EStatCard + ELineChart + EDataTable | 指标按主题合并，改变周期后核对曲线与明细的时间范围。 |
| 对象详情 `#/play/templates/detail` | ERecordProfile + EDataOverview + EChartCard | 返回入口和对象标识在前，按业务分区。由列表进入时返回原筛选、页码和滚动位置。 |
| 设置表单 `#/play/templates/settings` | EForm + EFormItem + EInput / ESwitch | 标题分组，操作区统一保存或取消。校验失败保留草稿，取消恢复最近保存的值。 |

接入业务时，分页查询可用 usePagedList，个人设置可用 EAccountSummary 与 ESettingsRow，系统配置沿用 EConfigCenterPage 的表格和字段编辑。管理员登录用 EAdminLogin 与 createAdminSession，服务端确认会话后再跳转。

## 页面层级

- 单列设置和表单在 EAdminShell 路由设置 `meta.pageWidth: 'narrow'`，页头与正文共同居中，最大宽度 50rem。列表和概览使用默认全宽，配置分组根据可用宽度换列。

- EAdminLayout 顶栏默认显示唯一路由标题。#breadcrumb 替换定位导航，#header 和 #user 放顶栏操作与账号。#sidebar 只定制侧栏内部导航，保留 #logo、#footer 和窄屏抽屉。#pageHeader 与 #actions 同行，按需放补充信息和页面操作。默认插槽承载正文。原有 EAdminShell 未显示顶栏标题时保留正文页头。
- 二级菜单需要在标题右侧补充短标识时，使用菜单子项的可选 `suffix`（如 Playground 的组件导出名）。标题仍用 `title`，面包屑不展示辅助文本。
- EPageTable 沿父容器传递可用高度与 min-h-0。默认分页由 total、page、pageSize 驱动，需要替换分页内容时才用 #pagination。不要叠加外层卡片或固定到浏览器窗口。
- 切换内容插槽用 `ETabs`（`items` 与 `#tab-键名`），只切换一个值用根入口 `ESegmented`（`v-model` 与 `options`，每项含 `label`、非空 `value` 和可选 `count`）。薄封装保留 shadcn-vue 原组件的默认外观，分别复用 Tabs 和 Toggle Group，不改写底色、圆角和选中态。分段单选提供 `label` 或 `aria-label`，不重复拼装 `EToggleGroup`。选项多或文案长用下拉，快捷账期配自定义日期范围用 `ERecordPeriod`，操作用 `EButton`。先核对项目实际导出，5.2.0 尚无 `ESegmented`。
- 同一任务的摘要与图表放在同一区域。区块先用标题和留白分组，避免每个数值、按钮、表格外再套一层卡片。
- 表格只按已提交条件设置 filtered，区分首次为空、筛选无结果和请求失败。重试由调用方发起。
- 保留数字精度、完整列和排序。宽表允许局部横向滚动，正文与工具栏需重排。使用 ETable 的 stack 模式前验证排序与行操作。

## 独立列表的默认组合

- 先用 EPageTable 的 #toolbar 放查询或视图切换。需要关键词搜索时用 EListToolbar，附加条件放它的 #filters。无搜索需求时不占空行。#actions 从左到右放状态、次操作、主操作，状态不能插进按钮组。跳转用 EButton as-child 包单个 RouterLink，执行动作用 EButton。工具栏功能图标直接具名导入 Lucide，行操作用 #cell-actions 内的 ERecordActions 绑定 button。
- 全量数据先筛选再分页。服务端分页保留接口 total，切换筛选回第一页，分页和排序不能再次切片。受控排序在 asc 与 desc 之间切换。独立列表绑定 total，单页保留分页。明细中的嵌入表和明确要求的网格视图保留原布局。
- 长文使用 ETooltip overflow，短文不重复提示。触发器含操作时将 #trigger 的 textRef 绑定到实际截断的文字节点。自动列宽下限制文字的最大宽度，验证长值不会把操作列挤出视口。触屏可读完整内容，链接仍可直接跳转。窄屏优先让工具栏换行，有行操作时检查堆叠行内入口，宽表只在表身横向滚动。
- 业务差异优先通过 #cell-*、#empty 和 #stack-row 处理。任务轮询、权限判断、接口参数留在业务层。出现重复布局先查现有模板，避免复制表格、分页和提示组件。

## 验收

在 390、768、1440 像素宽度检查长文本、空结果、失败重试、侧栏开合、键盘访问和深浅主题。验证主要任务能完成、取消和返回。用真实入口截图检查同层级对齐，避免按钮换行后与相邻分组混淆。
