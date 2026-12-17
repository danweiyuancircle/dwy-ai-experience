先按 [版本与源码定位](../version-resolution.md) 确认项目实际依赖，再读取本资料中的版本说明。

EUI 4 起只核对 @dwydev/eui 的版本和导出。下文 0.x 版本号属于历史独立包。按主 Skill 的按需接入规则操作。

# @dwydev/eui/admin

0.7.0 起前端管理框架使用 `@dwydev/eui/admin`。从 `@dwydev/admin-kit` 迁移时同步替换依赖、全部子入口、CSS 导入和 Tailwind 扫描路径。下方 0.6.0 及更早版本记录属于旧包。

0.7.1 起 ERecordSearch 与 EListToolbar 使用原生搜索语义并请求关闭系统自动填充。提示文字保持简短，不在搜索框中收集登录资料。错误和重试统一用 ERequestFeedback，区分参数无效、请求失败和无数据。

## Playground 管理系统

工作区的单列设置页在路由上指定 `meta.pageWidth: 'narrow'`，EAdminShell 将页头与正文一起居中。表格与概览默认全宽。固定分页时父容器提供确定高度，长列表在表格内滚动。

进入「管理系统」后选择组件，先查交互示例和代码，再通过「查看集成效果」核对后台页面。文档对应工作区源码，复用前核实项目实际安装的版本与导出。

- 列表优先在 EPageTable 的 toolbar 使用 EListToolbar。关键词按 search 提交，下拉按 update:filter 筛选并回第一页。额外条件使用 filters，页面操作使用 EPageTable 的 actions。多选项避免并排铺按钮。
- 个人设置优先使用 EAccountSummary 与 ESettingsRow。值与操作左右对齐，修改时再打开 EFormDialog。不要把示例账号和本地演示存储搬到业务项目。
- EListToolbar、EAccountSummary、ESettingsRow、窄版页宽和 EPageTable.mobileLayout 从 0.6.0 起提供。该版要求 EUI ^2.8.0，EKit ^0.9.0 或 ^0.10.0。使用 stack 前确认列表无需表头排序和展开行。ERecordEllipsis 的 class 限制文字宽度，tooltipClass 控制提示层。
- 在 Playground「管理系统 → 全部组件」按场景核对 26 个组件。回归覆盖筛选、换页、详情返回、失败重试、保存和取消。使用真实接口时由宿主管理权限与数据，不能照搬演示数据。

0.5.0 版本更新。后台组件统一使用 E 前缀，例如 EPageTable、ERecordSearch 和 EAdminShell。删除原导出名。

当前源码使用 E 前缀公开导出，与 0.4.0 的旧名称不兼容。业务模板直接使用新名，例如从 `@dwydev/eui/admin/components` 导入 `EPageTable`、`ERecordSearch` 和 `EStatusBadge`。分页表的 `filtered` 取已提交的筛选条件；零条记录时自动提示调整条件。

管理后台模块、路由装配及 EAdminShell 布局。项目使用 0.3.0 时可阅读 [0.3.0 接入说明](v0/0.3.0.md)；其他版本不能直接套用。

从消费项目锁文件与安装产物确认版本。对照 `@dwydev/eui@版本` 标签下的 `frontend/eui/src/admin` 检查 props、插槽、初始化和生命周期。默认分支可能包含尚未发布的能力。

0.2.0 重写 AdminShell，并移除旧版内置主题、通知和用户菜单；0.3.0 新增组件、composables、分页列表等子入口，EUI peer 下限为 2.7.2。升级时核实宿主插槽与配套版本，不能把 0.3.0 接口用于 0.1.x。
