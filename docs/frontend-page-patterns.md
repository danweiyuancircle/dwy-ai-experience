# 前端页面组合规范

沿用项目现有 EConfigProvider、主题、明暗模式和设计 Token。切换主题后检查表格、弹层和图表。不要为单个页面复制主题或覆盖全局组件默认值。

## 先选页面，再选组件

| 任务 | 组合方式 | 选型依据 |
| --- | --- | --- |
| 查询并管理记录 | EPageTable + EListToolbar + usePagedList | 查询和下拉筛选放 toolbar，全局操作放 actions，行操作留在对应行 |
| 比较趋势 | EChartCard + ERecordMetric + ELineChart | 摘要和曲线使用同一范围。独立跳转的指标才拆成 EStatCard |
| 控制台 | EDataOverview + EMetricGrid | 用内容区宽度决定列数，避免侧栏展开挤压卡片 |
| 筛选后看详情 | ERecordBoard + ERecordPeriod + ERecordProfile | 筛选、汇总、明细分区，返回时保留查询 |
| 个人设置 | EAccountSummary + ESettingsRow | 摘要展示账号信息，设置行放单项操作，编辑时校验草稿，取消保留原值 |
| 系统配置 | EForm + EFormItem + EConfigFieldControl | 按配置分组编辑，校验通过后保存 |
| 管理员登录 | EAdminLogin + createAdminSession | 服务端确认会话后再跳转，不能以本地状态代替授权 |

[页面模板](#/templates)可查看源码，[管理后台](#/admin/dashboard)可在完整侧栏下验证。[业务场景](#/scenarios)演示从筛选到详情再返回。

## 页面层级

- 单列设置和表单在 EAdminShell 路由设置 `meta.pageWidth: 'narrow'`，页头与正文共同居中，最大宽度 50rem。列表和概览使用默认全宽，配置分组根据可用宽度换列。

- 页面标题只出现一次。已有 EAdminPageHero 时不要在内容内再次写同名标题。
- 用 Tabs 切换内容，列表状态优先用下拉选择。少量固定周期可用 ESegmentedFilter。用 EButton 执行操作，把刷新与导航分开。
- 同一任务的摘要与图表放在同一区域。区块先用标题和留白分组，避免每个数值、按钮、表格外再套一层卡片。
- 表格只按已提交条件设置 filtered，区分首次为空、筛选无结果和请求失败。重试由调用方发起。
- 保留数字精度、完整列和排序。宽表允许局部横向滚动，正文与工具栏需重排。使用 ETable 的 stack 模式前验证排序与行操作。

## 验收

在 390、768、1440 像素宽度检查长文本、空结果、失败重试、侧栏开合、键盘访问和深浅主题。验证主要任务能完成、取消和返回。用真实入口截图检查同层级对齐，避免按钮换行后与相邻分组混淆。
