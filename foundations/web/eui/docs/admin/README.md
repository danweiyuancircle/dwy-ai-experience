# @dwydev/eui/admin

当前源码需要 Vue ^3.5.47。升级时请同步更新应用依赖和锁文件。

成员管理和导入组件从 `@dwydev/eui/admin/components` 导入。EAdvancedFilter 只提交已应用的条件，EColumnSettings 将原始 columns 转为当前可见列。EPageTable 开启 selectable 后将 v-model:selectedKeys 与 EBatchActionBar 的 v-model 绑定到同一数组。表头复选框作用于当前页，跨页选择由宿主合并。EUI 3.1.1 起默认居中且无文字，selectAllLabel 可指定短文字，selectionDisabled 禁用选择，rowSelectionLabel 指定行选择的无障碍名称。EWorkspaceSwitcher 只切换标识，宿主负责权限与空间隔离。EActivityLog 只接收可展示的记录。

EImportWizard 使用 v-model:step（1–4）、ready 和 busy。宿主提供文件解析、映射和校验，监听 submit，在写入成功后进入第 4 步。Playground 示例仅解析无引号 UTF-8 CSV，最大 1 MB，数据仅保存在当前页面内存。


Vue 3 **管理框架与通用组合组件**：模块装配菜单与路由，统一壳布局、页头、面包屑、列表状态和管理页面展示。不读取产品 API、store 或领域模型。

在 Playground 的「管理系统」中选择组件，可运行示例、查看源码并跳转到完整后台。`EListToolbar`、`EAccountSummary` 和 `ESettingsRow` 从 `@dwydev/eui/admin/components` 导入，分别用于列表查询与下拉筛选、账号摘要和单项设置。业务数据和保存逻辑由调用方提供。

## 安装

使用 EUI 的 EAdminLayout 和统一主题。安装 @dwydev/eui、vue、vue-router、axios、dayjs 和基础 UI 所需 peer。

### Vite 跨仓联调注意（file: / 源码 alias）

若用 `file:` 或 alias 指 monorepo **源码**（而非已发布 dist），宿主 `vite.config` 必须 **dedupe 并钉死 `vue` / `vue-router`** 到应用自身 `node_modules`，否则会出现两份 vue-router，`useRoute()` inject 为 `undefined`，控制台页读 `.meta` 白屏：

```ts
resolve: {
  dedupe: ['vue', 'vue-router'],
  alias: {
    vue: fileURLToPath(new URL('./node_modules/vue', import.meta.url)),
    'vue-router': fileURLToPath(new URL('./node_modules/vue-router', import.meta.url)),
  },
}
```

发 npm 后消费 dist、peer 由宿主安装时通常无此问题。
## 快速接入（壳组件模式，适合营销 + 控制台共存）

```ts
import { createAdminShell, defineAdminModule, asMenuIcon, EAdminShell } from '@dwydev/eui/admin'
import { LayoutDashboard } from 'lucide-vue-next'

export const appShell = createAdminShell({
  title: 'My App',
  logo: '/logo.png',
  collapsedStorageKey: 'myapp:admin:sidebar:collapsed',
  routeMetaDefaults: { requiresAuth: true, layout: 'admin' },
  modules: [
    defineAdminModule({
      id: 'dashboard',
      order: 10,
      menu: { key: '/dashboard', label: '概览', icon: asMenuIcon(LayoutDashboard) },
      routes: [{
        path: '/dashboard',
        name: 'dashboard',
        component: () => import('./pages/Dashboard.vue'),
        meta: { title: '概览' },
      }],
    }),
    // 隐藏菜单、仅保留直访路由
    defineAdminModule({
      id: 'hidden-page',
      showInMenu: false,
      routes: [{ path: '/internal', name: 'internal', component: () => import('./pages/Internal.vue'), meta: { title: '内部' } }],
    }),
  ],
})

// router: [...publicRoutes, ...appShell.routes]
// layout:
// <EAdminShell v-bind="appShell.shellProps">
//   <template #header-extra>…用户菜单…</template>
// </EAdminShell>
```

## 纯后台父子路由

首版以**扁平绝对 path + 宿主渲染 EAdminShell** 为主（与 quant-cloud 一致）。
`path: '/'` + `children` 形态可在后续版本用 `createAdminShellRoute` 增强。

## 导出

| API | 说明 |
|-----|------|
| `createAdminShell` / `defineAdminModule` | 菜单 + 路由装配 |
| `EAdminShell` | 布局组件 |
| `EAdminPageHero` / `EAdminBreadcrumb` / `EAdminPageHeader` | 页头与面包屑 |
| `asMenuIcon` / `useAdminActiveKey` / `useAdminBreadcrumb` | 工具 |

## meta 约定

| 字段 | 说明 |
|------|------|
| `title` | 页头标题 |
| `description` | 页头副标题 |
| `menuKey` | 侧栏高亮（嵌套子页） |
| `pageHero` | 默认 true；false 时页面自管页头 |
| `breadcrumb` | 覆盖自动面包屑 |

## 不负责

鉴权守卫、角色模型、业务 header 内容、HTTP / Pinia。

## 通用管理组件

0.7.1 配合 EUI ^2.8.0 和 EKit ^0.9.0、^0.10.0 或 ^0.11.0 使用。单列设置页在路由设置 `meta.pageWidth: 'narrow'`，页头与正文一同居中。列表默认全宽，分页表格在有明确高度的父容器内可固定表头。无排序、展开需求的列表可用 `mobileLayout="stack"` 在窄屏展示卡片。

```ts
import { EPageTable, ERecordSearch, ERequestFeedback, EConfigFieldControl } from '@dwydev/eui/admin/components'
import { usePagedList } from '@dwydev/eui/admin/composables'
import { STATUS_TONE } from '@dwydev/eui/admin/status/tone'
```

`components` 还提供总览/统计卡、记录详情/代码/省略/日期展示、状态徽章、筛选器、图表容器及确认执行。图表容器不引入 Plotly。密码字段和产品领域页面不在本包内。

应用只加载一次 @dwydev/eui/theme。

### 分页状态

`ERecordSearch` 的 `label` 提供持久、视觉隐藏的输入标签；省略时沿用 `placeholder`。输入法合成回车不提交。用户手动删空或点击清空按钮时会先更新 `modelValue`，再各发一次 `clear` 与 `search`；`clear` 只用于通知，宿主统一在 `search` 中请求，避免重复加载。外部直接清空 `modelValue` 不触发搜索。

`EPageTable` 的 `filtered` 表示本次查询已应用筛选。零条记录时组件自动给出调整条件的提示，已有 `#empty` 可覆盖默认展示。

`EPageTable` 在实际横向溢出时显示滑动提示，并使滚动区可键盘聚焦。需要常驻的行操作列直接使用既有列属性 `{ key: 'actions', title: '操作', width: 80, fixed: 'right' }`；仅固定较窄的操作列，避免占满窄屏。列定义及 `#cell-*` 插槽仍原样转交 EUI。

根入口 `ETable` 的普通字符串列内置全文提示。`EPageTable` 或自定义列需要全文提示时，在 `#cell-列键` 中使用 `ETooltip overflow`。从 `@dwydev/eui` 导入 `ETooltip`，使用 `<ETooltip overflow class="max-w-48" :content="row.name" />`。卡片简介可传 `:lines="2"`。仅在文本实际截断时开启全文提示与键盘停靠，完整文本与占位符不增加 Tab 次数。

```ts
const list = usePagedList({
  fetcher: async ({ page, pageSize, keyword }, request) => {
    const result = await hostApi.list({ page, pageSize, keyword })
    if (request.isCurrent()) hostSummary.value = result.summary
    return { items: result.items, total: result.total }
  },
})
```

`hostApi` 与 `hostSummary` 由产品提供。单参数 fetcher 继续兼容，分页统一使用 @dwydev/eui/admin/composables。

- `error` 保留原始失败对象；当前失败清空数据但不向调用方抛出，便于页面区分失败和零条记录。
- 每次 `load` 开始清旧错误，旧请求成功/失败/finally 不得覆盖新请求。
- `invalidate()` 停止 loading 并淘汰在途请求，保留数据、错误与筛选，允许之后再次加载。
- `reset()` 另清空数据/错误/关键词，恢复初始每页条数和排序。
- Vue 作用域销毁时自动 invalidate；底层 HTTP 不会被取消。

### 构建与实际制品验收

运行 pnpm --dir foundations/web/eui test、build 和 smoke:pack 验证统一产物。

## 配置中心与公告管理

从 @dwydev/eui/admin/config 导入 EConfigCenterPage，传入 ConfigCenterApi 实例。通过 @dwydev/eui/admin/announcements 使用 EAnnouncementManager，传入 AnnouncementAdminApi 以及返回起止日期的 initialWindow 函数。宿主负责登录、权限、路由、业务日期和服务端错误转换。接口返回已解包的 data，不能把尚未保存的表单当成服务端结果。
