# EUI 页面设计风格规范

> 本规范约束使用 @dwydev/eui 时的组件选择、token 和视觉写法。页面放哪些信息、内容是否真实、需要覆盖哪些状态，遵循 `dwy-ui`；两者冲突时，以真实内容和完整状态为准。

## 一、设计风格定位

**shadcn 风格 + 中后台场景**：干净、克制、功能优先。不追求视觉冲击力，追求信息密度和操作效率。

| 维度 | 规范 |
|------|------|
| 风格 | 扁平、无装饰、留白适度 |
| 色彩 | 中性灰为主，主色点缀，不超过 3 种颜色 |
| 圆角 | 统一 `rounded-md`（0.625rem），不混用不同圆角 |
| 阴影 | 仅 `shadow-xs` / `shadow-sm`，不用 `shadow-lg` 及以上 |
| 边框 | 1px `border-border`，不用粗边框 |
| 同组文字操作 | 导航保留链接，弹窗和命令用 EButton。同级入口统一字号、颜色、手形指针、悬浮底色和键盘焦点，分别检查浅色与深色。禁用和加载状态不显示可点击提示。 |
| 图标 | 功能图标直接从 `lucide-vue-next` 按需具名导入，例如 `import { CircleHelp, Download, Package } from 'lucide-vue-next'`。不全量导入、不另建图标映射或包装组件，不混用其他图标库或 emoji。已有组件自带图标时不重复添加。纯图标按钮提供 `aria-label`，文字旁的装饰图标设 `aria-hidden="true"`。品牌标志、插画和数据图形按项目设计。 |
| 字体 | 系统字体栈（不引入额外字体），依赖 Tailwind 默认 |

## 二、颜色系统

### 语义色（直接使用，不写具体色值）

| 用途 | Tailwind class | 说明 |
|------|---------------|------|
| 页面背景 | `bg-background` | 浅色/深色自动切换 |
| 主文本 | `text-foreground` | 最高对比度 |
| 次要文本 | `text-muted-foreground` | 描述、辅助信息 |
| 主色按钮/强调 | `bg-primary text-primary-foreground` | 主操作 |
| 次要按钮 | `bg-secondary text-secondary-foreground` | 次要操作 |
| 卡片背景 | `bg-card text-card-foreground` | 卡片容器 |
| 危险/错误 | `text-destructive` / `bg-destructive` | 删除、错误 |
| 状态提示 | `bg-success text-success-foreground`、`bg-warning text-warning-foreground`、`bg-info text-info-foreground`、`bg-error text-error-foreground` | 基础库内置亮暗配色，身份标签另用 `identity`。后台优先直接用 `EStatusBadge`。 |
| 边框 | `border-border` | 统一边框色 |
| 输入框边框 | `border-input` | 表单控件 |
| 聚焦环 | `ring-ring` | focus 状态 |

### 禁止

- **禁止**写死色值（如 `bg-[#3B82F6]`），必须用语义 token
- **禁止**用 `bg-blue-500` 等 Tailwind 原始色（除了 chart 场景）
- **禁止**超过 3 种颜色混用

### 主题色

EUI 支持 7 种主题色，通过 `<html class="theme-blue">` 切换，代码中不需要关心具体色值：

neutral（默认）| blue | green | rose | orange | violet | slate

## 三、暗色模式

- 所有页面必须同时支持亮色和暗色
- 使用语义色 token 自动适配，不需要手写 `dark:` 前缀
- 特殊场景需要区分时使用 `dark:` 变体
- 背景层级：`bg-background` > `bg-card` > `bg-muted`
- 暗色模式下避免纯白文字，用 `text-foreground` 自动适配

## 四、布局规范

### 页面结构

先按[前端页面组合规范](frontend-page-patterns.md)选择标准列表、统计明细、网格列表、数据概览、对象详情或设置表单。在 EUI Playground 搜索「页面模板」查看同一布局中的六种示例。

- `EAdminLayout` 的顶栏默认显示唯一路由标题。`#sidebar` 定制侧栏内部导航，保留 `#logo`、`#footer` 与抽屉。`#breadcrumb` 替换默认定位，`#header` 与 `#user` 放顶栏操作与账号。`#pageHeader` 和 `#actions` 同行，正文放默认插槽。旧版 `EAdminShell` 没有顶栏标题时保留正文页头。
- 统计明细用 `ERecordBoard` 的 `#filters` 与 `#actions` 同行展示筛选和操作。`#notice`、`#summary` 和明细不再套卡。汇总使用紧凑的 `ERecordMetric`。
- 服务端分页排序用 `<EPageTable :sort-state="{ key: sortBy, order }" @sort="onSort" />`。列设 `sortable: true`，在 `onSort(key, order)` 中更新查询、回到第一页并请求数据。表头按升序和降序切换，保留接口行序。
- 标准列表将查询放到 `EPageTable` 内，表身独立滚动。默认分页留在容器底部，替换内容使用 `#pagination`。以下片段用于已有顶栏标题的布局。

```vue
<script setup lang="ts">
import { ref } from 'vue'
import { EListToolbar, EPageTable } from '@dwydev/eui/admin/components'
import { useLocalList } from '@dwydev/eui/admin/composables'

const rows = ref([{ id: 1, name: '张三' }])
const { table, keyword, search } = useLocalList(rows, row => row.name)
</script>

<template>
  <EPageTable v-bind="table" class="min-h-0 flex-1" row-key="id" mobile-layout="stack" :columns="[{ key: 'name', title: '姓名' }]">
    <template #toolbar>
      <EListToolbar v-model="keyword" placeholder="姓名" :maxlength="64" @search="search" />
    </template>
  </EPageTable>
</template>
```

### 间距规则

只允许这些档：`0`、`1`、`2`、`4`、`6`。落地页区块还可以用 `8`、`10`、`12`、`16`、`24`。`auto` 只用于外边距居中。禁止半档（`1.5`、`2.5`）、禁止 `3` 和 `5`、禁止 `p-[18px]` 这类任意值。固定顶栏的高度和主体让位用同一档，不能各写一个数。

| 场景 | 间距 | 说明 |
|------|------|------|
| 页面内边距 | `p-6` | 24px |
| 区块间距 | `gap-6` | 24px |
| 卡片内边距 | `p-4` 或 `p-6` | 16px 或 24px |
| 表单项间距 | `space-y-4` | 16px |
| 按钮间距 | `gap-2` | 8px |
| 同组筛选工具栏 | `flex flex-wrap items-center gap-2` | 下拉框、搜索框、查询按钮的可见边框之间统一留 8px，换行也保留 8px |
| 紧凑元素间距 | `gap-1` | 4px |

由工具栏容器统一设置间距。给表单项预留宽度时，让内部控件填满该宽度；不额外给单个控件加横向 margin。同组筛选项靠起点排列，只有独立的页面操作区（如新建、导出）才靠另一端对齐。

### 按钮选择与放置

- 保存、发布、确认删除等业务操作显示动词文字；工具栏可给文字配图标。同一操作组保持一致。
- 关闭、帮助、更多操作等含义明确的工具可用纯图标，提供具体的 `aria-label`；行内高频操作直接显示文字，其余收进菜单。
- `EButton` 省略 `size` 时跟随 `EConfigProvider.size`。显式 `icon`、`icon-sm`、`icon-lg` 保持方形尺寸。

- 表单/弹窗的操作按钮**右对齐**：`flex justify-end gap-2`
- 次要操作在前（左），主操作在后（右）
- 危险操作用 `variant="destructive"`，放最右

## 五、组件使用规范

### 优先级

**命名审查必检**：`E` 代表 Easy。所有自有 UI 组件使用大写 `E` 加 PascalCase 名称，例如 `EText`、`EPageTable`。新增组件的文件名（去掉 `.vue`）、组件名、公开导出名和模板标签必须一致；出现 `eText`、`PageTable` 等写法时，须修正后才能通过评审。

所有自有 Vue UI 组件（基础控件、业务组件和页面组件）统一使用 `E` + PascalCase，文件名、公开组件名和模板标签一致。页面模板用 E 组件组合界面；已有组件能表达的结构、文字和交互直接复用。缺少能力时，在合适层级实现有明确用途的 E 组件，把语义 HTML、键盘交互和无障碍属性封装在组件内部。Vue 的 `template`、`slot`、路由出口等框架机制按原名使用。

组件直接使用 E 前缀导出，消费方使用相同名称。`EText`、`EPage` 是命名示例，使用前核对目标包是否已导出。

| 需求 | 使用 | 不使用 |
|------|------|--------|
| 按钮 | `<EButton>` | `<button>` |
| 输入框 | `<EInput>` | `<input>` |
| 下拉选择 | `<ESelect>` | `<select>` |
| 开关 | `<ESwitch>` | `<input type="checkbox">` |
| 表格 | `<ETable>` | `<table>` |
| 弹窗 | `<EDialog>` | 自定义 modal |
| 轻提示 | `useMessage()` / `toast()` | `alert()` |
| 表单 | `<EForm>` | `<form>` |
| 确认框 | `<EConfirmDialog>` | `confirm()` |

### 表单

> **禁止使用原生 `<form>` 标签。** 所有表单必须使用 `<EForm>` 组件，EForm 内置 vee-validate 校验、provide/inject 上下文传递、统一的 label 布局和 reset/validate API，原生 `<form>` 无法与 EUI 表单体系集成。

```vue
<!-- 标准表单 -->
<EForm ref="formRef" :model="model" :rules="rules" label-width="80px">
  <EFormItem label="名称" prop="name">
    <EInput v-model="model.name" placeholder="请输入" />
  </EFormItem>
  <EFormItem>
    <EButton variant="outline" @click="handleReset">重置</EButton>
    <EButton @click="handleSubmit">提交</EButton>
  </EFormItem>
</EForm>
```

### 表格页

标准列表默认单行。筛选用 EListToolbar 的 `#filters`，搜索在筛选之后，页面级导航、说明与导出同行靠右，用图标配文字。手机可用带无障碍名称的图标按钮。业务对象标题和订阅状态仅在对象详情中保留。
同一页面内切换多个独立业务视图必须用 `ETabs`，禁止用一排 `EButton`、链接或分段选择器模拟标签。刷新等操作独立靠右，不能作为标签。状态、日期等同一数据集的筛选放在当前视图工具栏。窄屏标签单行横滑，表体滚动时保留标签和分页。
切换内容插槽用 `ETabs`（`items` 与 `#tab-键名`），只切换一个值用根入口 `ESegmented`（`v-model` 与 `options`，每项含 `label`、非空 `value` 和可选 `count`）。薄封装保留 shadcn-vue 原组件的默认外观，分别复用 Tabs 和 Toggle Group，不改写底色、圆角和选中态。分段单选提供 `label` 或 `aria-label`，不重复拼装 `EToggleGroup`。选项多或文案长用下拉，快捷账期配自定义日期范围用 `ERecordPeriod`，操作用 `EButton`。先核对项目实际导出，5.2.0 尚无 `ESegmented`。
- 窄屏需要紧凑明细时，`EPageTable mobile-layout="stack"` 用 `#stack-row="{ row, index }"` 替换逐字段布局。行点击与分页仍由表格管理，原有表头排序要提供等效入口。
- 链接溢出使用 `<ETooltip overflow :content="name"><template #trigger="{ textRef }"><EButton variant="link" class="max-w-full"><span :ref="textRef" class="truncate">{{ name }}</span></EButton></template></ETooltip>`。只测量实际截断文字，链接保留原点击行为。纯文字直接用 overflow。以上插槽须核对安装版本支持。
- 管理端独立列表默认用带分页的 `EPageTable`，单页也保留总数和分页。`#toolbar` 放 `EListToolbar`，搜索和筛选同行，`#actions` 放新建等页面操作，行操作用 `ERecordActions`。同步时间、数量等状态放在整个按钮组之前，禁止穿插在按钮之间。按钮间距 8px，主操作在最右，窄屏优先整组换行。窄屏换行，表身独立滚动，分页固定在底部。接口已分页时直接绑定返回总数与当前页，禁止二次切片。接口返回全量时用 `useLocalList` 先筛选再分页。

不要手拼 `ETable` 和 `EPagination`。详情内嵌短明细可用 `ETable`。查询失败用 `ERequestFeedback` 保留条件并提供重试。

### 弹窗

- 表单弹窗用 `<EFormDialog>` 或 `<EDialog>` + 表单
- 确认操作用 `<EConfirmDialog>`
- Dialog 内容超长时自动滚动（body 区域），header/footer 固定
- `maxWidth` 控制宽度：表单弹窗 `500px`，详情弹窗 `600px`

## 六、排版规范

| 元素 | class | 场景 |
|------|-------|------|
| 页面标题 | `text-2xl font-semibold` | h1 |
| 区块标题 | `text-lg font-semibold` | h2 |
| 卡片标题 | `text-base font-medium` | h3 |
| 正文 | `text-sm` | 默认文本 |
| 辅助文字 | `text-sm text-muted-foreground` | 描述、提示 |
| 小字 | `text-xs text-muted-foreground` | 时间戳、标签 |

### 禁止

- **禁止**超过 `text-3xl` 的字号（中后台不需要）
- **禁止**用 `font-bold`（用 `font-semibold` 或 `font-medium`）
- **禁止**正文用 `text-xs`（太小）

## 七、交互规范

### 状态反馈

| 操作 | 反馈方式 |
|------|---------|
| 表单提交成功 | `toast.success('保存成功')` 或 `useMessage().success()` |
| 字段校验失败 | 在对应字段显示错误并保留输入 |
| 提交请求失败 | 在当前操作区说明失败原因，保留输入供重试 |
| 删除确认 | `<EConfirmDialog type="warning">` |
| 异步加载 | `<ETable :loading="true">` 或 `<ESkeleton>` |
| 空数据 | `<EEmpty>` |

### 过渡动画

- 弹窗/抽屉：EUI 组件内置，不需要额外处理
- 列表切换：`<Transition>` + `duration-200`
- 加载态：`<ESkeleton>` 占位，不用空白闪烁
- **禁止**花哨动画（弹跳、旋转入场等）

### 响应式

| 断点 | 宽度 | 场景 |
|------|------|------|
| sm | 640px | 手机横屏 |
| md | 768px | 平板 |
| lg | 1024px | 小桌面 |
| xl | 1280px | 标准桌面 |

中后台**壳**必须在 375px 可用：`EAdminLayout` 默认窄屏抽屉，不要再假设最小 `md`。

| 场景 | 要求 |
|------|------|
| 布局壳 | `EAdminLayout` 375px 可开抽屉；顶栏不裁切 |
| 列表 | 默认横滑。内容型列表（摘要、说明）用 `mobile-layout="stack"` 出卡片键值。操作密的后台表保持 `scroll`。**禁止**页面 `if (isMobile) 删 columns`。`EPagination` 默认 `mode="auto"` |
| 表单 | 标签置顶 / `EField orientation="responsive"` |
| 提示 | 重要信息需可通过键盘和触屏获取。普通辅助提示用 `<ETooltip content="导出筛选结果"><EButton>导出</EButton></ETooltip>` |

## 八、ESelect 特殊约束

- `option.value` **不能为空字符串**（reka-ui 不支持）
- 需要"全部"选项时 value 用 `'all'`，不用 `''`

## 九、卡片/面板规范

```vue
<ECard title="订单摘要">
  <EStatistic title="已完成订单" :value="1234" />
</ECard>
```

- 目录页使用根入口的 ECardGrid，直接放 ECard。卡片继承主题 rounded-xl 和单层边框，不在页面重写圆角。根据可用宽度自动排为一、二或三列。
- 使用 ECard 的 header 和 footer 插槽时，标题、状态放在 header，正文和指标放在默认插槽，操作放在 footer。组件负责内边距、对齐和底部分隔线。仅使用默认插槽时可自行组合 ECardHeader 等子组件。
- EViewToggle 放在搜索工具栏右侧，v-model 使用 grid 或 list。两种布局共用查询结果、权限和操作。手机上只显示图标，列表用 ETable 的 mobile-layout="stack"。
- 长文本从 `@dwydev/eui` 导入 `ETooltip`。普通字符串列沿用表格内置省略。自定义列使用 `<ETooltip overflow class="max-w-48" :content="row.name" />`，卡片简介使用 `<ETooltip overflow :lines="2" :content="row.description" />`。直接传原文，无需插槽。默认单行，`lines` 可取 1 或 2，`emptyText` 默认为 `—`。用 `class` 约束触发文字宽度，`tooltipClass` 仅用于浮层。
- 仅实际截断时提供全文阅读。检查悬停、键盘聚焦、移入浮层、点按固定、选中复制、Esc 与外部关闭。浮层随主题切换，开关时保持行高和相邻行位置不变。
- EPageTable 放在有明确高度的 flex 容器内，沿途使用 min-h-0。保留表格内部滚动，不给分页加 fixed 定位。验收窄屏下的搜索、视图切换、长文本、表头和分页。
- 统计卡片用紧凑内边距 `p-4`
- 统计卡片仅用于用户当前任务需要的真实指标，不作为页头装饰

## 十、代码自检清单

AI 生成页面代码后，逐条验证：

| # | 检查项 |
|---|--------|
| 0 | 新建或修改的业务模板使用 E 前缀 UI 组件；组件文件、导出和模板命名一致 |
| 1 | 颜色只用语义 token（bg-primary/text-foreground 等），不写死色值 |
| 2 | 图标只用 lucide-vue-next，无 emoji |
| 3 | 表单必须用 EForm，表单控件用 EUI 组件，禁止原生 `<form>` 和原生 HTML 控件 |
| 4 | 按钮操作区右对齐，次要在前主要在后 |
| 5 | 弹窗指定 maxWidth，不让内容无限撑开 |
| 6 | 可交互元素有 hover 反馈和 cursor-pointer |
| 7 | 文本层级清晰：标题 semibold、正文 sm、辅助 muted-foreground |
| 8 | 暗色模式下所有元素可见可读 |
| 9 | 空状态用 EEmpty，加载态用 loading prop 或 ESkeleton |
| 10 | ESelect 选项 value 不为空字符串 |
