# EUI 页面设计风格规范

> 本规范约束使用 @dwydev/eui 时的组件选择、token 和视觉写法。页面放哪些信息、内容是否真实、需要覆盖哪些状态，遵循 `dwy-product-ui-guidelines`；两者冲突时，以真实内容和完整状态为准。

## 一、设计风格定位

**shadcn 风格 + 中后台场景**：干净、克制、功能优先。不追求视觉冲击力，追求信息密度和操作效率。

| 维度 | 规范 |
|------|------|
| 风格 | 扁平、无装饰、留白适度 |
| 色彩 | 中性灰为主，主色点缀，不超过 3 种颜色 |
| 圆角 | 统一 `rounded-md`（0.625rem），不混用不同圆角 |
| 阴影 | 仅 `shadow-xs` / `shadow-sm`，不用 `shadow-lg` 及以上 |
| 边框 | 1px `border-border`，不用粗边框 |
| 图标 | 只用 `lucide-vue-next`，不用 emoji、不用其他图标库 |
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

后台页头和列表分别复用 EAdmin 的页头与分页表。直接从公开入口导入。

```vue
<script setup lang="ts">
import { EAdminPageHeader } from '@dwydev/eui/admin'
import { EPageTable } from '@dwydev/eui/admin/components'
</script>

<template>
  <EAdminPageHeader title="用户管理" />
  <EPageTable :columns="[{ key: 'name', title: '姓名' }]" :data="[]" />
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

管理系统优先组合 `@dwydev/eui/admin/components` 的 `EPageTable`、`ERecordSearch` 和 `EStatusBadge`。查询控件放 `#toolbar`，页面操作放 `#actions`。将已提交的筛选条件传成 `filtered`，查询失败使用 `ERequestFeedback` 提供重试。下例适用于仅依赖 EUI 的页面。

```vue
<!-- 筛选栏 -->
<EForm inline :model="filters">
  <EFormItem label="关键词">
    <EInput v-model="filters.keyword" placeholder="搜索..." />
  </EFormItem>
  <EFormItem>
    <EButton @click="search">搜索</EButton>
  </EFormItem>
</EForm>

<!-- 表格 -->
<ETable :data="list" :columns="columns" :loading="loading" />

<!-- 分页 -->
<EPagination
  v-model="page"
  :total="total"
  v-model:pageSize="pageSize"
  :page-sizes="[10, 20, 50, 100]"
  show-size-changer
  show-total
/>
```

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
| 提示 | 禁止 hover-only 作为唯一入口（`ETooltip trigger="auto"`） |

## 八、ESelect 特殊约束

- `option.value` **不能为空字符串**（reka-ui 不支持）
- 需要"全部"选项时 value 用 `'all'`，不用 `''`

## 九、卡片/面板规范

```vue
<ECard title="订单摘要">
  <EStatistic title="已完成订单" :value="1234" />
</ECard>
```

- 卡片用 `rounded-lg border bg-card`，不加阴影
- 卡片标题和内容间距 `mb-4`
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
