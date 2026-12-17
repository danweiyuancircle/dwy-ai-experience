<script setup lang="ts">
import { ref, useId } from 'vue'
import { z } from 'zod'
import { useMessage, useMessageBox } from '@dwydev/eui'
import { confirmThen, EConfigFieldControl, ESettingsRow, type ConfigFieldSpec } from '@dwydev/eui/admin/components'
import { formatFileSize } from '@dwydev/eui/kit'

defineProps<{
  /** 组件文档直接操作八种字段，不提交演示草稿。 */
  fieldsOnly?: boolean
}>()

const defaults = {
  title: '团队工作台', enabled: true, language: 'zh', date: '2026-04-01',
  count: 20, ratio: 0.8, limit: 10485760, timeout: 300,
}
const schema = z.object({
  title: z.string().trim().min(1).max(32), enabled: z.boolean(), language: z.enum(['zh', 'en']),
  date: z.string().date(), count: z.number().int().min(1).max(100),
  ratio: z.number().min(0).max(1), limit: z.number().min(1), timeout: z.number().min(1),
})
type Field = { key: keyof typeof defaults, label: string, spec: ConfigFieldSpec }
const languages = [{ value: 'zh', label: '简体中文' }, { value: 'en', label: 'English' }]
const units: Record<string, number> = { KB: 1024, MB: 1048576 }
const groups: { title: string, fields: Field[] }[] = [
  { title: '基本设置', fields: [
    { key: 'title', label: '站点名称', spec: { kind: 'string', maxLength: 32 } },
    { key: 'enabled', label: '允许导出', spec: { kind: 'bool' } },
    { key: 'language', label: '默认语言', spec: { kind: 'enum', options: languages } },
    { key: 'date', label: '生效日期', spec: { kind: 'date', required: true } },
  ] },
  { title: '用量限制', fields: [
    { key: 'count', label: '并发上限', spec: { kind: 'int', min: 1, max: 100 } },
    { key: 'ratio', label: '预警比例', spec: { kind: 'float', min: 0, max: 1 } },
    { key: 'limit', label: '文件大小', spec: {
      kind: 'byte', min: 1, unitOptions: Object.keys(units).map(value => ({ value, label: value })),
      fromBytes: (bytes, unit) => bytes / units[unit],
      toBytes: (amount, unit) => Math.round(amount * units[unit]),
    } },
    { key: 'timeout', label: '请求超时', spec: { kind: 'duration', min: 1 } },
  ] },
]
const saved = ref({ ...defaults })
const draft = ref({ ...defaults })
const selected = ref<typeof groups[number]>()
const unit = ref('MB')
const formId = useId()
const error = ref('')
const box = useMessageBox()
const toast = useMessage()

function display(key: Field['key']) {
  const values = saved.value
  if (key === 'limit') return formatFileSize(values.limit)
  if (key === 'timeout') return values.timeout + ' 秒'
  if (key === 'language') return languages.find(item => item.value === values.language)!.label
  if (key === 'enabled') return values.enabled ? '允许' : '禁止'
  if (key === 'ratio') return Math.round(values.ratio * 100) + '%'
  return String(values[key])
}

function edit(group: typeof groups[number]) {
  draft.value = { ...saved.value }
  error.value = ''
  unit.value = 'MB'
  selected.value = group
}

function apply() {
  const result = schema.safeParse(draft.value)
  if (!result.success) {
    const field = selected.value?.fields.find(item => item.key === result.error.issues[0].path[0])
    error.value = '请检查' + field?.label
    return
  }
  saved.value = result.data
  selected.value = undefined
}

function reset() {
  return confirmThen(box, toast, {
    title: '恢复默认设置', message: '将重置本页的所有示例配置。', failure: '重置失败',
    run: async () => { saved.value = { ...defaults } },
  })
}
</script>

<template>
  <div v-if="fieldsOnly" class="grid gap-6 lg:grid-cols-2">
    <EForm v-for="group in groups" :key="group.title" :model="draft" label-position="top">
      <ETypography as="h2" class="mb-4 font-semibold">{{ group.title }}</ETypography>
      <EFormItem v-for="field in group.fields" :key="field.key" :label="field.label" :prop="field.key">
        <EConfigFieldControl v-model="draft[field.key]" v-model:unit="unit" :spec="field.spec" />
      </EFormItem>
    </EForm>
  </div>
  <div v-else class="space-y-4">
    <div class="flex flex-wrap items-center justify-between gap-2">
      <ETypography variant="muted">仅在本页演示，离开后恢复默认值。</ETypography>
      <EButton variant="outline" size="sm" @click="reset">恢复默认</EButton>
    </div>
    <div class="grid gap-4 grid-cols-[repeat(auto-fit,minmax(min(100%,25rem),1fr))]">
      <ECard v-for="group in groups" :key="group.title" class="gap-4 py-5 shadow-none">
        <template #header>
          <div class="flex items-center justify-between px-4 sm:px-6">
            <ETypography as="h2" class="font-semibold">{{ group.title }}</ETypography>
            <EButton variant="outline" size="sm" :aria-label="'修改' + group.title" @click="edit(group)">修改</EButton>
          </div>
        </template>
        <div class="divide-y">
          <ESettingsRow v-for="field in group.fields" :key="field.key" :label="field.label">
            <ETypography variant="muted" class="max-w-[65%] break-all">{{ display(field.key) }}</ETypography>
          </ESettingsRow>
        </div>
      </ECard>
    </div>
    <EFormDialog v-if="selected" :open="true" :title="selected.title" :form="formId" confirm-text="应用"
      @update:open="open => { if (!open) selected = undefined }">
      <EForm :id="formId" :model="draft" label-position="top" @submit="apply">
        <EFormItem v-for="field in selected.fields" :key="field.key" :label="field.label" :prop="field.key">
          <EConfigFieldControl v-model="draft[field.key]" v-model:unit="unit" :spec="field.spec" />
        </EFormItem>
        <EAlert v-if="error" variant="destructive" :title="error" />
      </EForm>
    </EFormDialog>
  </div>
</template>
