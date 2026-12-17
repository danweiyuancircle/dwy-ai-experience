<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { useRouter } from 'vue-router'
import { EImportWizard } from '@dwydev/eui/admin/components'
import type { TraceItem, UploadFile } from '@dwydev/eui'
import { active, record, validateMembers } from './members'

const router = useRouter()
const step = ref<1 | 2 | 3 | 4>(1)
const sample = '姓名,邮箱,部门\n周雨,zhou@example.com,产品部\n王晨,invalid,研发部\n张宇航,user0@example.com,运营部'
const files = ref<UploadFile[]>([])
const selectedFile = ref('csv')
const size = computed(() => new Blob([content.value]).size + ' B')
const current = ref('')
const content = ref('')
const problem = ref('')
const busy = ref(false)
const imported = ref(0)
const mapping = ref<Record<string, string>>({})
const targets = [{ key: 'name', label: '姓名' }, { key: 'email', label: '邮箱' }, { key: 'department', label: '部门' }]
const answers = ref<Record<string, string | number>>({ duplicate: 'skip' })
const questions = [{ key: 'duplicate', label: '如何处理重复记录？', options: [
  { label: '跳过重复记录', value: 'skip' }, { label: '覆盖姓名和部门', value: 'replace' },
] }]

function reset() {
  selectedFile.value = 'csv'
  step.value = 1
  current.value = content.value = problem.value = ''
  files.value = []
  answers.value = { duplicate: 'skip' }
}
function load(name: string, text: string) {
  current.value = name
  content.value = text.replace(/^\uFEFF/, '').trimEnd()
  mapping.value = Object.fromEntries(targets.map(t => [t.key, headers.value.includes(t.label) ? t.label : '']))
  problem.value = !content.value || rows.value.length < 1 || content.value.includes('"') ||
    headers.value.some(h => !h) || new Set(headers.value).size !== headers.value.length
    ? '需要无引号的 CSV，首行字段名不能为空或重复，至少包含一条数据。' : ''
}
watch(files, async (list, _, cleanup) => {
  const raw = list[0]?.raw
  if (!raw) return
  let stale = false
  cleanup(() => stale = true)
  busy.value = true
  try {
    const text = await raw.text()
    if (!stale) load(raw.name, text)
  } catch (error) {
    if (!(error instanceof DOMException)) throw error
    if (!stale) problem.value = '文件无法读取，请重新选择。'
  } finally {
    if (!stale) busy.value = false
  }
}, { deep: true })
const lines = computed(() => content.value.split(/\r?\n/).map(line => line.split(',').map(v => v.trim())))
const headers = computed(() => lines.value[0])
const rows = computed(() => lines.value.slice(1))
const mapped = computed(() => targets.map(t => headers.value.indexOf(mapping.value[t.key])))
const result = computed(() => validateMembers(
  active.value.members, rows.value, headers.value.length, mapped.value, answers.value.duplicate === 'replace',
))
const trace = computed<TraceItem[]>(() => [
  { id: 1, title: '已解析 ' + rows.value.length + ' 条记录', status: 'success' },
  { id: 2, title: '字段映射完成', status: 'success' },
  { id: 3, title: result.value.errors.length ? result.value.errors.length + ' 条记录未采用' : '校验通过',
    status: result.value.errors.length ? 'warning' : 'success', detail: result.value.errors.join('\n') },
])
const ready = computed(() => {
  if (step.value === 1) return !!current.value && !problem.value
  if (step.value === 2) return !mapped.value.includes(-1) && new Set(mapped.value).size === targets.length
  return step.value === 3 && result.value.count > 0
})
function submit() {
  if (step.value !== 3 || !ready.value) return
  imported.value = result.value.count
  active.value.members = result.value.members
  record('导入或更新 ' + imported.value + ' 名成员')
  step.value = 4
}
</script>
<template>
  <EImportWizard v-model:step="step" :ready="ready" :busy="busy" @submit="submit" @cancel="reset">
    <ETypography variant="muted">{{ active.label }} · 仅在当前页面内存中演示，刷新后清空。</ETypography>
    <div v-if="step === 1" class="space-y-3">
      <ETypography>选择 UTF-8 CSV（不含引号，最多 1 MB），或使用示例文件。</ETypography>
      <EUpload :model-value="files" accept=".csv" :auto-upload="false" :max-size="1" :limit="1" :disabled="busy"
        @update:model-value="$event.length ? files = $event : reset()" />
      <EButton variant="outline" :disabled="busy" @click="reset(); load('会员名单.csv', sample)">使用示例文件</EButton>
      <ETypography v-if="problem" role="alert">{{ problem }}</ETypography>
      <ECodeBlock v-else-if="current" :filename="current" :code="content.split('\n').slice(0, 6).join('\n')" />
    </div>
    <div v-else-if="step === 2" class="space-y-3">
      <div v-for="field in targets" :key="field.key" class="flex items-center gap-4">
        <ELabel>{{ field.label }}</ELabel>
        <ESelect v-model="mapping[field.key]" :aria-label="field.label" :options="headers.map(value => ({ value, label: value }))" />
      </div>
      <ETypography v-if="!ready" variant="muted">请为每个字段选择不同的来源列。</ETypography>
      <ECodeBlock :filename="current" :code="content.split('\n').slice(0, 6).join('\n')" />
    </div>
    <div v-else-if="step === 3" class="grid rounded-md border md:grid-cols-[13rem_1fr]">
      <div class="space-y-3 bg-muted/40 p-4">
        <ETypography variant="large">导入文件</ETypography>
        <EFileTree :data="[{ key: 'files', label: '用户数据', children: [{ key: 'csv', label: current }, { key: 'log', label: '校验日志' }] }]"
          v-model="selectedFile" />
      </div>
      <div class="min-w-0 space-y-4 divide-y p-4">
        <EAttachment :files="[{ uid: 'csv', name: current, status: 'success', sizeLabel: size }]" />
        <EQuestionnaire v-model="answers" :questions="questions" class="pt-4" />
        <ETrace v-if="selectedFile === 'csv'" :items="trace" class="pt-4">
          <template #detail="{ item }"><ECodeBlock filename="error.log" :code="item.detail" /></template>
        </ETrace>
        <ECodeBlock v-else filename="validation.log" :code="result.errors.join('\n') || '校验通过'" />
      </div>
    </div>
    <div v-else class="space-y-3">
      <ETypography>已导入或更新 {{ imported }} 名成员</ETypography>
      <EButton @click="router.push('/admin/ops/members')">查看成员</EButton>
    </div>
    <template #summary><template v-if="step === 3">{{ rows.length }} 条记录，{{ result.count }} 名成员可导入</template></template>
  </EImportWizard>
</template>
