# @dwydev/eui-react

## 0.1.0 - 2026-12-17

- EAdminShell 默认固定顶栏、分离正文和菜单滚动，按 activeKey 或 scrollKey 重置正文。后台表头吸顶并保留宽表横向滚动。

- EAdminShell 支持 Sidebar-07 布局和嵌套菜单，EDropdown 允许指定展开方向。

- 收银台默认本地生成付款码，展示订单号、渠道及状态徽标，轮询核对订单、用户、金额和渠道。Playground 分列 shadcn/ui 基础封装、EUI 组合与业务组件。

- 新增独立 admin 入口、配置式侧栏和页头、指标卡、面积图及支持远程分页的表格。Playground 按公开组件拆分并提供完整运营后台示例。
- useTheme 支持独立切换明暗模式和品牌色，Playground 展示中性与六套品牌色。
- 用 shadcn CLI 管理官方源码和指纹，固定直接运行时依赖，新增按需构建检查及 icons 子入口。
- EAutocomplete 选项选择改用 onValueChange，onChange 只处理输入事件。关单使用站内确认框。

- 日期选择及表单日期字段改为 Popover + Calendar，单日与范围共用 React DayPicker。提交值仍为本地 YYYY-MM-DD。

- 修复 ESelect 已选时清空按钮与下拉图标重叠，清空后恢复原有间距。

- 首个独立 React 网站组件包，包含 EConfigProvider、主题、配置式基础控件、表单、数据展示、导航和反馈。
- 新增 core、auth、payment、charts、motion 子入口。复用通用 TypeScript、设计变量和支付状态规则，无 Vue 运行时依赖。
- 配套独立 Playground 与画廊网站样例，新增安装包回归和独立发布流程。
