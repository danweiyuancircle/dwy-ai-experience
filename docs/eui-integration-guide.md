# @dwydev/eui 集成指南

在你的 Vue 3 项目中集成 @dwydev/eui 组件库。

## 1. 安装依赖

### 安装组件库

从公开 npm 安装已发布版本，无需源码仓库权限：

```bash
pnpm add @dwydev/eui
```

### 安装 Peer Dependencies

```bash
pnpm add -D tailwindcss @tailwindcss/vite tw-animate-css
```

| 包名 | 版本要求 | 说明 |
|------|---------|------|
| `tailwindcss` | `^4.0.0` | CSS 框架 |
| `@tailwindcss/vite` | `^4.0.0` | Vite 插件 |
| `tw-animate-css` | `^1.0.0` | 动画工具类 |

### 已知问题：vue-sonner 需手动安装

`vue-sonner` 已声明在 EUI 的 `dependencies` 中，但 pnpm 的严格依赖提升策略可能导致它无法被项目正确解析。如果使用 Toast 组件时遇到模块找不到的错误，需手动安装：

```bash
pnpm add vue-sonner
```

## 2. 配置 Vite

```ts
// vite.config.ts
import tailwindcss from '@tailwindcss/vite'
import vue from '@vitejs/plugin-vue'
import { defineConfig } from 'vite'

export default defineConfig({
  plugins: [vue(), tailwindcss()],
})
```

## 3. 引入样式

```css
/* src/style.css */
@import "@dwydev/eui/theme";
```

> 主题 CSS 已内置 `@source` 指令，Tailwind 会自动扫描组件使用的工具类，无需手动配置。

### 可选：按需引入主题

```css
/* 完整主题（推荐） */
@import "@dwydev/eui/theme";

/* 或分别引入 */
@import "@dwydev/eui/theme/tokens";  /* 基础变量 + Tailwind */
@import "@dwydev/eui/theme/dark";    /* 暗色模式 */
```

## 4. 注册组件

## EUI 4 按需接入

只安装 `@dwydev/eui`，所有子入口共享同一个版本。移除旧的四个独立依赖，分页改从 @dwydev/eui/admin/composables 导入，其余子路径接到对应新入口。按实际使用的模块安装 peer，工具入口需要 axios、dayjs，后台路由需要 vue-router。

- 基础组件从 `@dwydev/eui` 具名导入。工具、后台、认证和支付分别从 `@dwydev/eui/kit`、`@dwydev/eui/admin`、`@dwydev/eui/auth`、`@dwydev/eui/payment` 按需导入。工具项目不加载主题。
- 不用 app.use(EUI) 全量注册，不在公共入口遍历组件、聚合导出或预加载全部模块。仅类型引用使用 import type。后台、账户、收银台和图表按路由或实际操作动态导入，避免通过公共布局提前引用。
- UI 应用根部接入 EConfigProvider，Tailwind 之后只引入一次 `@dwydev/eui/theme`。所有模块复用主题，不另引业务 CSS，不额外扫描整个 node_modules 或 dist。统一主题包含公共样式和扫描生成的工具类，JS 摇树不会自动删除这些 CSS。
- 生产构建检查首屏静态依赖、异步分块和 CSS 的 gzip 体积。仅按钮页面不得带入后台、认证、支付或工具模块，纯工具入口不得带入 UI 和主题。升级前后比较同一页面，发现首屏增加要定位具体导入链。

### 按需导入

```ts
// 在组件中按需导入
import { EButton, EInput, ETable } from '@dwydev/eui'
```

适合对打包体积敏感的场景，支持 Tree-shaking。

### 可选图表与动效

`ETransition` 从 `@dwydev/eui` 导入，使用单个子节点及 Vue 的 `v-if` 或 `v-show`。预设为 `fade`（默认）、`slide-up` 和 `scale`，`appear` 控制初次挂载是否播放。

使用图表时安装相同版本的 Unovis Vue 和 TypeScript 包。使用布局动效时安装 Motion for Vue。

```bash
pnpm add @unovis/vue@1.8.1 @unovis/ts@1.8.1
pnpm add motion-v@2.13.0
```

```vue
<script setup lang="ts">
import { ref } from 'vue'
import { EButton, ECard, ETransition } from '@dwydev/eui'
import { ELineChart } from '@dwydev/eui/charts'
import { EMotionList } from '@dwydev/eui/motion'

const visible = ref(true)
const tasks = ref([{ id: 1, title: '审核内容' }, { id: 2, title: '处理工单' }])
const categories = ['周一', '周二', '周三']
const series = [{ key: 'resolved', label: '已处理', values: [4, null, 0] }]
</script>

<template>
  <ECard title="处理趋势">
    <EButton @click="visible = !visible">切换图表</EButton>
    <ETransition preset="slide-up">
      <ELineChart v-if="visible" label="处理趋势" :categories="categories" :series="series" />
    </ETransition>
  </ECard>
  <EButton @click="tasks = [...tasks].reverse()">反转任务顺序</EButton>
  <EMotionList :items="tasks" item-key="id">
    <template #default="{ item }">{{ item.title }}</template>
  </EMotionList>
</template>
```

- `ELineChart` 和 `EBarChart` 使用 `categories` 与 `series`，各系列的 `values` 按标签顺序传入。用 `null` 表示缺失，`0` 会保留。系列 `key` 要稳定且唯一。
- `EDonutChart` 接收带 `key`、`label`、`value` 的 `items`，数值须为有限非负数。总和为零时显示空态。
- 三种图表共享 `label`、`height`（默认 240 px）、`loading` 与 `formatValue`。颜色从当前 EUI 主题继承，具体数值可在图下方展开。
- `EMotionList` 渲染 `ul/li`，`item-key` 指向稳定、唯一的字符串或数字字段。排序和增删由业务控制。基础转场、列表和图表遵循系统的减少动态效果设置。
- 组合图、图表联动、手势或复杂动画编排可在应用中直接使用原库。图表可继续放在 `ECard` 或 EAdmin 的 `EChartCard` 内。[Unovis Vue](https://unovis.dev/docs/quick-start/) · [Motion for Vue](https://motion.dev/docs/vue)

## 5. 全局配置 EConfigProvider（必须）

**EConfigProvider 是使用 EUI 的前置条件。** 必须在 App 根组件用 `<EConfigProvider>` 包裹整个应用，否则以下功能不生效：

- **国际化** — 日期选择器、日历等组件将显示英文而非中文
- **全局尺寸** — 无法统一控制所有组件的尺寸
- **弹层层级** — Dialog/Drawer/Popover 等弹层 z-index 无法统一管理
- **UI 文案** — 确定/取消/暂无数据等通用文案无法全局配置

### 基础用法

```vue
<!-- App.vue -->
<script setup lang="ts">
import { EConfigProvider } from '@dwydev/eui'
</script>

<template>
  <EConfigProvider>
    <RouterView />
  </EConfigProvider>
</template>
```

使用默认配置即可满足中文项目需求，无需传任何 props。

### Props

| Prop | 类型 | 默认值 | 说明 |
|------|------|--------|------|
| size | `'sm' \| 'default' \| 'lg'` | `'default'` | 所有组件的全局尺寸 |
| zIndex | `number` | `2000` | 弹层组件的基准 z-index |
| locale | `Record<string, string>` | 见下方 | 国际化配置 |

### locale 配置

locale 是一个扁平的键值对象，`name` 字段为 BCP 47 语言标签，控制日期类组件的本地化显示；其余字段为 UI 通用文案。

文案支持局部覆盖并与默认中文合并；运行期更新响应式生效。`name` 不会自动翻译 UI 文案，切换语言时应同时提供对应文案。`EDatePicker` 显式的 `placeholder`、`startPlaceholder`、`endPlaceholder`、`rangeSeparator` 优先于 locale，包括显式空字符串。

| 字段 | 默认值 | 说明 |
|------|--------|------|
| name | `'zh-CN'` | BCP 47 语言标签，控制 EDatePicker、ECalendar 等组件的月份名、星期名、年份格式 |
| confirm | `'确定'` | 确认按钮文案 |
| cancel | `'取消'` | 取消按钮文案 |
| close | `'关闭'` | 关闭按钮文案 |
| loading | `'加载中...'` | 加载状态文案 |
| empty | `'暂无数据'` | 空状态文案 |
| search | `'搜索'` | 搜索占位文案 |
| selectPlaceholder | `'请选择'` | 选择器默认占位文案 |
| inputPlaceholder | `'请输入'` | 输入框默认占位文案 |
| datePickerPlaceholder | `'请选择日期'` | 日期、月、年模式默认占位文案 |
| datePickerStartPlaceholder | `'开始日期'` | 区间起始占位文案 |
| datePickerEndPlaceholder | `'结束日期'` | 区间结束占位文案 |
| datePickerRangeSeparator | `'至'` | 区间占位及已选值分隔符 |

### 自定义配置示例

```vue
<EConfigProvider
  size="sm"
  :z-index="3000"
  :locale="{
    name: 'en-US',
    confirm: 'OK',
    cancel: 'Cancel',
    close: 'Close',
    loading: 'Loading...',
    empty: 'No data',
    search: 'Search',
    selectPlaceholder: 'Please select',
    inputPlaceholder: 'Please input',
    datePickerPlaceholder: 'Pick a date',
    datePickerStartPlaceholder: 'Start date',
    datePickerEndPlaceholder: 'End date',
    datePickerRangeSeparator: 'to',
  }"
>
  <RouterView />
</EConfigProvider>
```

### 嵌套覆盖

EConfigProvider 支持嵌套，内层配置覆盖外层，适用于局部区域需要不同配置的场景：

```vue
<EConfigProvider>                                          <!-- 全局中文 -->
  <EConfigProvider :locale="{ name: 'en-US', ... }">      <!-- 局部英文 -->
    <EDatePicker type="month" />                           <!-- 显示英文月份 -->
  </EConfigProvider>
</EConfigProvider>
```

## 6. 主题配置（可选）

### 暗色模式 + 主题切换

```vue
<script setup lang="ts">
import { useTheme } from '@dwydev/eui'

const { isDark, toggleDark, colorTheme, setColorTheme } = useTheme()
</script>

<template>
  <EButton @click="toggleDark">
    {{ isDark ? '切换亮色' : '切换暗色' }}
  </EButton>

  <EButton @click="setColorTheme('blue')">
    蓝色主题
  </EButton>
</template>
```

### 内置 7 种颜色主题

| 主题名 | 说明 |
|--------|------|
| `neutral` | 默认主题 |
| `blue` | 蓝色 |
| `green` | 绿色 |
| `rose` | 玫红 |
| `orange` | 橙色 |
| `violet` | 紫色 |
| `slate` | 石板灰 |

## 7. Composables

### useMessage

```ts
import { useMessage } from '@dwydev/eui'

const message = useMessage()

message.success('操作成功')
message.error('操作失败')
message.warning('警告信息')
message.info('提示信息')
```

### useNotification

```ts
import { useNotification } from '@dwydev/eui'

const notification = useNotification()

notification.success({
  title: '操作成功',
  message: '数据已保存',
})
```

## 完整示例

### 最小项目结构

```
my-app/
├── src/
│   ├── style.css          # @import "@dwydev/eui/theme"
│   ├── main.ts            # 按需导入
│   └── App.vue
├── index.html
├── vite.config.ts         # tailwindcss 插件
├── tsconfig.json
└── package.json
```

### package.json 依赖

```json
{
  "dependencies": {
    "@dwydev/eui": "^4.0.0",
    "vue": "^3.5.47"
  },
  "devDependencies": {
    "@tailwindcss/vite": "^4.0.0",
    "@vitejs/plugin-vue": "^6.0.0",
    "tailwindcss": "^4.0.0",
    "tw-animate-css": "^1.0.0",
    "vite": "^8.0.0"
  }
}
```
