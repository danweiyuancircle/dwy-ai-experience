# 后台模块

使用 `@dwydev/eui/admin` 的 `defineAdminModule` 描述模块，通过 `createAdminShell` 生成路由、菜单与布局属性。宿主提供权限、路由守卫、品牌和用户状态。公开页面与控制台共存时，单独延迟加载 `EAdminShell`，共享一个 Vue 和 vue-router 实例。

| 场景 | 公开入口与约束 |
|---|---|
| 筛选与分页 | 从 `@dwydev/eui/admin/components` 引入 EListToolbar、EPageTable。通过 `@dwydev/eui/admin/composables` 的 usePagedList 处理分页与刷新，切换筛选后重置页码。 |
| 批量操作 | 表格和 EBatchActionBar 共享选中键，权限与提交由宿主控制。 |
| 配置与公告 | 从 `@dwydev/eui/admin/config` 和 `@dwydev/eui/admin/announcements` 引入 EConfigCenterPage、EAnnouncementManager，注入接口与业务日期。 |
| 状态与反馈 | 状态颜色用 `@dwydev/eui/admin/status/tone`，失败重试用 ERequestFeedback。 |

只加载统一主题。回归菜单选中、返回、侧栏折叠、表头固定、窄屏滚动和确认取消。
