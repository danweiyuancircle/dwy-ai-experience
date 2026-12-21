# Changelog

## 0.9.2 - 2026-12-17

- 扩展 ekit 兼容范围，支持 0.13.x，保留已有版本支持。

## 0.9.1 - 2026-12-15

- EPageTable 透传 selectAllLabel、selectionDisabled 和 rowSelectionLabel。表头全选需要搭配 EUI 3.1.0 或更高版本。

## 0.9.0 - 2026-12-14

- 新增配置中心与公告管理子路径，宿主提供数据接口和业务日期。

## 0.8.0 - 2026-12-14

- 支持 EUI 3 和 EKit 0.12。

- 破坏性变更：使用方需将共享依赖升级到 Vue ^3.5.47，再更新本包。

- 组件入口新增 EAdvancedFilter、EBatchActionBar、EColumnSettings、EActivityLog、EWorkspaceSwitcher、EImportWizard。EPageTable 通过 selectable 和 v-model:selectedKeys 支持受控选择。

## 0.7.1 - 2026-12-13

- ERecordSearch 和 EListToolbar 使用搜索框语义，关闭浏览器自动填充提示，保留统一清空按钮和输入法处理。
- 支持 EKit 0.11 系列。

## 0.7.0 - 2026-12-13

- 破坏性变更：前端管理框架更名为 EAdmin。将依赖、导入、样式及 Tailwind 扫描路径中的 `@dwydev/admin-kit` 替换为 `@dwydev/eadmin`，保留原子路径和组件名。
- Playground 文档入口改为 `#/eadmin`，整合示例继续使用 `#/admin/dashboard`。

## 0.6.0 - 2026-12-13

- ERecordEllipsis 外部样式应用于触发文字，提示层样式用 tooltipClass，避免长文本撑宽表格。

- EAdminShell 支持路由 meta.pageWidth = 'narrow'，页头和正文共同居中，默认仍占满工作区。
- EPageTable 填充布局固定表头，翻页和首条记录变化后回到顶部，窄屏堆叠去掉重复边框。调整概览、查询、详情和账号设置间距。

- 新增 EListToolbar、EAccountSummary、ESettingsRow。查询条件和账号操作由宿主提供，沿用 EUI 主题。
- 修复 EAdminShell 内容滚动区裁切边缘控件焦点环的问题，保留原有页头对齐。
- 修复 EChartCard 的 extra 插槽在 ECard 标题右侧不显示的问题。
- EPageTable 支持 mobileLayout，默认仍为横滑。内容列表可选 stack，依赖表头排序或展开行的表格继续使用 scroll。

## 0.5.0 - 2026-12-06

- 后台组件统一使用 E 前缀，例如 EPageTable、ERecordSearch 和 EAdminShell。删除原导出名。

## 0.4.0 - 2026-12-06

- PagedTable 支持 filtered，区分无记录和筛选无结果，保留自定义空状态插槽。
- 状态徽章使用 EUI 内置的亮暗配色，配套 EUI 最低版本升至 2.8.0。

## 0.3.0

- 新增 components、composables、paged-list、status/tone 子入口和显式 style.css，原根 API 保持兼容。
- 收口 quant 与 App Cloud 已复用的管理组合组件，保留 OverviewCard 和 WindowToggle 兼容名。
- usePagedList 合并 error、invalidate、reset、isCurrent 及作用域销毁保护。
- EUI peer 下限调整为 2.7.2，包含标签关联及输入操作可访问性修复；声明生成出现 TypeScript 错误时构建失败。
- 搜索支持持久标签、清空后恢复查询及输入法组合保护；折叠首页保留名称，长文本支持键盘全文提示，表格横向溢出可通过键盘操作并显示提示。
- 新增真实组件交互、跨请求状态及干净 tarball 消费/类型验收。

## 0.2.0

### Changed

- 发布包名保持 `@dwydev/admin-kit`。`@dwydev/admin-shell` 在 npm 上不存在，OIDC 不能创建新包（PUT 返回 404）

- 以 quant-cloud 控制台实战版为基座整体重写：AdminShell 收敛为「meta 驱动 + header-center/extra 插槽」,
  不再内置用户菜单 / 通知 / 主题 chrome（宿主经插槽自行组装,与 quant-cloud 用法一致）
- logoTo / collapsedStorageKey / PageHero 壳级页级双开关 / 面包屑末项去链接 / header 插槽 pointer-events 穿透

### Added

- `CreateAdminShellOptions.menuFilter`:侧栏菜单角色过滤谓词(只裁菜单不动路由)
- `asMenuIcon`:lucide 组件 → eui MenuItem.icon 类型收口
- 自带 vitest 单测(路径归一 / 菜单 order / meta 合并 / menuFilter)

### Removed

- `features`(theme/notifications/userMenu)与 `theme.css` —— 破坏性变更,宿主改经插槽组装

## 0.1.0

### Added

- 初版：`createAdminShell` / `defineAdminModule` 模块装配
- `AdminShell`（基于 eui `EAdminLayout`）+ `#header-extra` + 折叠持久化
- `AdminPageHero` / `AdminBreadcrumb` / `AdminPageHeader`（meta 驱动页头）
- `showInMenu` / `menuKey` / `pageHero` / `breadcrumb` 约定
