# @dwydev/eui-react

适用于 React 19 的网站组件。使用 shadcn CLI 生成的官方组件，基础控件使用配置和 React 组合，跨页面主题偏好使用 Zustand。Vue 消费项目继续使用 @dwydev/eui。

## 新站接入

在仓库根目录执行以下命令。私有工作区中的引用始终通过构建后的公开入口消费。

```sh
pnpm install --frozen-lockfile
pnpm --dir foundations/web/eui-react build
pnpm --dir foundations/web/playground-react dev
```

打开 Playground 的画廊商店可以复制完整 App.tsx。示例包含站点布局，使用 Tailwind CSS 4 和 `@dwydev/eui-react/icons`。运行 `pnpm --dir foundations/web/eui-react starter` 可生成包含本地安装包的独立项目归档，解压后执行 `pnpm install --frozen-lockfile` 和 `pnpm dev`。

已有 React 19 应用只使用组件时，无需配置 Tailwind 扫描或安装 shadcn CLI。通过 `pnpm --dir foundations/web/eui-react pack` 生成 tgz，将其放到应用根目录并执行 `pnpm add ./dwydev-eui-react-0.1.0.tgz`。

```tsx
import { useState } from 'react'
import { EConfigProvider, ESelect } from '@dwydev/eui-react'
import '@dwydev/eui-react/theme'

export default function EApp() {
  const [series, setSeries] = useState<string>()
  return (
    <EConfigProvider defaultTheme="system" preset="blue">
      <ESelect aria-label="系列" clearable filterable value={series} onChange={setSeries}
        options={[{ label: '海岸', value: 'sea' }, { label: '山野', value: 'mountain' }]} />
    </EConfigProvider>
  )
}
```

每份文档只在根部挂载一次 EConfigProvider。useTheme 切换 light、dark、system。受控模式同时提供 theme、onThemeChange。preset 支持 blue、green、rose、orange、violet 和 slate。省略时使用中性主题。自定义品牌在主题样式之后覆盖 :root 和 .dark 的语义变量。useToast 返回站点通知函数。

## 按需接入

| 入口 | 说明 |
| --- | --- |
| 根入口 | 基础、展示、表单、弹层、导航、表格、上传和反馈。优先 options、fields、columns，复杂内容使用 render、children |
| /theme | 编译后的 CSS，含全局基础样式、明暗色和品牌预设，只导入一次 |
| /core | 与 Vue 共用的请求、日期、校验、脱敏、文件、Cookie、存储与复制工具。浏览器 API 只在客户端调用 |
| /auth | 邮箱登录、注册、重设密码、账户设置和 API Key。由宿主提供真实服务、校验、会话与权限，切换账户时更新 accountId |
| /payment | 订单状态、收银台和弹窗。宿主注入订单、查询和关单接口。默认使用 qrcode.react 在本地生成二维码，可通过 renderCode 自定义。仅服务端终态触发完成回调 |
| /admin | EAdminShell、EAdminPage、EPageTable、EStatCard、EAreaChart。菜单由宿主传入，权限由服务端校验 |
| /charts | 单序列柱形图和折线图，支持正负值 |
| /motion | 进入视口淡入，尊重减少动态效果设置 |

EUpload 负责文件选择和前端校验，实际传输和服务端校验由宿主处理。EFormDialog 保存失败时抛出可向用户展示的错误，输入保留。ETable 的排序作用于传入的数据，远程分页交给业务层。EPageTable 可传 pagination 和 pageSizes 配合服务端分页，此时 data 只传当前页，排序及过滤由应用完成。图表两组不可累加的指标请传 stacked={false}。

后台参考 [shadcn/ui Dashboard](https://ui.shadcn.com/blocks/dashboard) 的 dashboard-01。传入 `layout="sidebar-07"` 启用 [图标侧栏](https://ui.shadcn.com/blocks/sidebar)，菜单项通过 `children` 配置一层子链接。`open` 与 `onOpenChange` 可配对控制桌面折叠。两种布局都占满动态视口，侧栏菜单和正文独立滚动，顶栏、品牌和账户区固定。正文内的 ETable 与 EPageTable 默认表头吸顶。切换 activeKey 只重置正文，多个路由共用选中项时传入 scrollKey={route}。宿主负责站内路由，保留真实 href 和修饰键行为。可运行示例见 foundations/web/playground-react/src/admin/EAdmin.tsx，使用本地演示数据。Sidebar 和 use-mobile 由 CLI 生成，主题沿用现有 sidebar 变量。

## 品牌色

根部使用 `<EConfigProvider preset="blue">` 固定蓝色。可选 neutral、blue、green、rose、orange、violet 和 slate。明暗模式独立配置。省略 preset 时，子组件可用 `useTheme().setPreset('blue')` 切换全站配色，刷新后恢复中性。受控模式用 onPresetChange 接收切换请求并更新 preset。

## 谁负责升级

应用只依赖精确版本的 `@dwydev/eui-react`、React 19 和 React DOM 19，提交锁文件并使用冻结安装。EUI 固定直接运行时依赖，间接依赖由应用锁文件固定。宿主升级 React 或使用 overrides 仍可能改变行为。组件 JS 支持 Vite tree shaking，主题 CSS 一次性加载。图表等重模块从子入口按需引入。

维护者在仓库根目录按顺序执行以下命令。检查可省略组件名以覆盖全部，更新只选择已审阅的组件。

```sh
pnpm --dir foundations/web/eui-react ui:check
pnpm --dir foundations/web/eui-react ui:diff button
pnpm --dir foundations/web/eui-react ui:update button
pnpm --dir foundations/web/eui-react ui:verify
```

官方文件在 foundations/web/eui-react/src/ui，由 CLI 管理，禁止手改。检查 foundations/web/eui-react/upstream.json 中的 CLI 版本和文件指纹、依赖清单及 pnpm-lock.yaml 的变化。配置、默认值和组合放在目录外。更新后复测 Playground，再发布 EUI。安装、构建和验证均不会自动同步上游。

EAutocomplete 受控输入通过 onValueChange 接收键入和选中结果。onChange 只接收真实输入事件。

## 回归与发布

先运行 typecheck、test、build、smoke:pack，再构建 foundations/web/playground-react。详情见 foundations/web/eui-react/tests/TEST_CASES.md。公共源码位于 foundations/web/eui/src/kit、foundations/web/eui/src/utils 和 foundations/web/eui/src/theme，变更时同时回归 Vue。上游升级先按组件核对差异和 NOTICE.md，保留本库的配置契约和交互测试。

正式发布仅走 .github/workflows/publish-eui-react.yml，需在 npm 配置对应的 OIDC Trusted Publisher，并确认标签、版本和变更记录一致。
