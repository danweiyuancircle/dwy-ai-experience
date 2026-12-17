# @dwydev/eui

从 4.1.0 起，自定义设密表单可从 `@dwydev/eui/auth/account` 导入 `EPasswordFields` 和 `createPasswordRules`。将 `EAuthCapabilities` 插槽的 `passwordPolicy` 传入字段的 `policy`，并用 `createPasswordRules(() => passwordPolicy, () => form.password)` 生成 EForm 规则。旧密码仅在修改已有密码时启用 `requireCurrentPassword`。宿主负责提交、会话校验和关闭时清空明文。

## EUI 4 按需接入

只安装 `@dwydev/eui`，所有子入口共享同一个版本。移除旧的四个独立依赖，分页改从 @dwydev/eui/admin/composables 导入，其余子路径接到对应新入口。按实际使用的模块安装 peer，工具入口需要 axios、dayjs，后台路由需要 vue-router。

- 基础组件从 `@dwydev/eui` 具名导入。工具、后台、认证和支付分别从 `@dwydev/eui/kit`、`@dwydev/eui/admin`、`@dwydev/eui/auth`、`@dwydev/eui/payment` 按需导入。工具项目不加载主题。
- 不用 app.use(EUI) 全量注册，不在公共入口遍历组件、聚合导出或预加载全部模块。仅类型引用使用 import type。后台、账户、收银台和图表按路由或实际操作动态导入，避免通过公共布局提前引用。
- UI 应用根部接入 EConfigProvider，Tailwind 之后只引入一次 `@dwydev/eui/theme`。所有模块复用主题，不另引业务 CSS，不额外扫描整个 node_modules 或 dist。统一主题包含公共样式和扫描生成的工具类，JS 摇树不会自动删除这些 CSS。
- 生产构建检查首屏静态依赖、异步分块和 CSS 的 gzip 体积。仅按钮页面不得带入后台、认证、支付或工具模块，纯工具入口不得带入 UI 和主题。升级前后比较同一页面，发现首屏增加要定位具体导入链。


`<EExpandableText :text="description" :rows="2" />` 适用于简介和摘要，保留换行，超出指定行数时在末尾显示「…展开」。默认两行。通过 EConfigProvider 的 expandText、collapseText 设置操作文案。

当前源码需要 Vue ^3.5.47。升级时请同步更新应用依赖和锁文件。

业务组件从 `@dwydev/eui` 导入。ECodeBlock 用 code 传入原文，可选行号、行标记、Diff 和 line 插槽。ETrace 以 items 描述步骤，detail 插槽展示日志。EAttachment 沿用 UploadFile，操作通过事件交给页面。EQuestionnaire 用 questions 和 v-model 收集答案。EFileTree 用 data 和 v-model 选择文件。示例见 Playground 的「业务」分组。

Vue 3 组件库，基于 Reka UI、Tailwind CSS 4 和 vee-validate。应用根节点必须配置 `EConfigProvider`；样式接入见仓库 `docs/eui-integration-guide.md`。

ETable 开启 `selectable` 后默认显示 48px 居中复选框，表头只切换当前页。需要表头文字时传入 `selectAllLabel="全选"`，跨页合并由调用方处理。

## 图表与动效

| 入口 | 组件 | 安装 |
| --- | --- | --- |
| `@dwydev/eui` | `ETransition`，预设 `fade`、`slide-up`、`scale` | 基础安装即可 |
| `@dwydev/eui/charts` | `ELineChart`、`EBarChart`、`EDonutChart` | `pnpm add @unovis/vue@1.8.1 @unovis/ts@1.8.1` |
| `@dwydev/eui/motion` | `EMotionList`，按稳定 ID 动画化增删与重排 | `pnpm add motion-v@2.13.0` |

图表沿用 EUI 的图表色板与浅色、深色主题，可展开数据明细。更复杂的图种、手势和动画编排可在业务页直接导入 Unovis 或 Motion for Vue。完整示例见 `docs/eui-integration-guide.md`。

## 日期选择器国际化

`EDatePicker` 默认占位为「请选择日期」，区间为「开始日期 至 结束日期」。在 `EConfigProvider.locale` 中局部覆盖 `datePickerPlaceholder`、`datePickerStartPlaceholder`、`datePickerEndPlaceholder`、`datePickerRangeSeparator` 即可统一文案，运行期切换立即生效。单日、月、年模式共用 `datePickerPlaceholder`。

```vue
<EConfigProvider :locale="{
  name: 'en-US',
  datePickerPlaceholder: 'Pick a date',
  datePickerStartPlaceholder: 'Start date',
  datePickerEndPlaceholder: 'End date',
  datePickerRangeSeparator: 'to',
}">
  <EDatePicker />
  <EDatePicker type="daterange" />
</EConfigProvider>
```

`locale.name` 仅控制日历月份、星期等日期格式，不自动翻译文案。组件显式传入的 `placeholder`、`startPlaceholder`、`endPlaceholder`、`rangeSeparator` 优先于全局配置，包括空字符串；分隔符同时用于占位和已选区间。

## 表单对话框（≥2.7.0）

给 `EForm` 设置页面内唯一 `id`，用 `EFormDialog` 的 `form` 关联。默认确认按钮通过原生 `submit` 进入 `EForm` 校验，业务只处理 `EForm` 的 `@submit`。`id` 是透传至原生 `<form>` 的属性，不是新增的 `EForm` prop。

以下组件由调用方传入异步 `save` 函数；成功后关闭，失败保留输入。`loading` 由业务维护，提交函数仍需防重入，以覆盖键盘或程序触发表单提交。

```vue
<script setup lang="ts">
import { computed, reactive, ref, useId } from 'vue'
import { z } from 'zod'
import { EAlert, EButton, EForm, EFormDialog, EFormItem, EInput } from '@dwydev/eui'

/** 保存回调由业务提供；请求失败应 reject，组件保留表单并展示错误。 */
const props = defineProps<{ save: (values: Record<string, unknown>) => Promise<void> }>()
const open = ref(false)
const loading = ref(false)
const error = ref('')
// 同一页面可挂载多个实例，关联 id 必须唯一。
const formId = useId()
const model = reactive({ name: '' })
const rules = z.object({ name: z.string().trim().min(1, '请输入名称').max(64, '最多 64 个字符') })
const confirmDisabled = computed(() => model.name.trim().length === 0)

/** EForm 仅在校验通过后触发；按钮禁用不能替代业务提交防重入。 */
async function handleSubmit(values: Record<string, unknown>) {
  if (loading.value) return
  loading.value = true
  error.value = ''
  try {
    await props.save(values)
    open.value = false
  } catch (cause) {
    error.value = cause instanceof Error ? cause.message : '保存失败'
  } finally {
    loading.value = false
  }
}
</script>

<template>
  <EButton @click="open = true">编辑</EButton>
  <EFormDialog
    v-model:open="open"
    title="编辑名称"
    description="保存后立即生效"
    :form="formId"
    :loading="loading"
    :confirm-disabled="confirmDisabled"
    confirm-text="保存"
  >
    <EAlert v-if="error" variant="destructive" :title="error" />
    <EForm :id="formId" :model="model" :rules="rules" @submit="handleSubmit">
      <EFormItem label="名称" prop="name" required>
        <EInput v-model="model.name" :maxlength="64" :disabled="loading" />
      </EFormItem>
    </EForm>
    <template #footer-leading>
      <EButton type="button" variant="ghost" :disabled="loading" @click="model.name = ''">
        清空
      </EButton>
    </template>
  </EFormDialog>
</template>
```

- `description`：提供对话框说明与可访问描述。
- `confirmDisabled`：仅禁用默认确认按钮，取消与关闭仍可用；业务规则由调用方决定。
- `footer-leading`：在默认取消、确认按钮前追加操作。完整 `footer` 插槽仍会覆盖全部默认 footer，包括 `footer-leading`；自定义按钮的禁用、loading 和提交关联由调用方负责。
- `loading`：禁用默认确认、取消，并阻止 X、Esc、遮罩关闭；父组件仍可主动设置 `open=false`。
- 设置 `form` 后不派发 `confirm`，不要同时把保存函数绑定至 `@confirm`。不要用原生 `form.submit()` 绕过 submit 事件与校验；程序触发使用关联表单的 `requestSubmit()`。

### 兼容旧用法

不传 `form` 时，默认确认按钮保持 `type="button"` 并派发 `confirm`；已有 `@confirm` 处理函数可以继续手动调用 `EForm` 的 `validate()`。`loading` 或 `confirmDisabled` 为真时不会派发 `confirm`。迁移至原生表单关联时，将保存逻辑移至 `EForm @submit`，移除旧 `@confirm` 提交绑定。
