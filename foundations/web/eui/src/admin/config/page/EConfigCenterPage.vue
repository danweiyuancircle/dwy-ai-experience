<!--
  配置中心：一组一张卡片，点击弹出该组全部字段进行编辑。
  控件只看行上的 value_type。谁能进这个页由宿主路由决定。
-->
<script setup lang="ts">
import { computed, onMounted, ref, useId } from 'vue'
import {
  EButton,
  EDialog,
  EEmpty,
  EForm,
  EFormDialog,
  EFormItem,
  ESpinner,
  useMessage,
  useMessageBox,
} from '../../../index'
import { EConfigFieldControl, type ConfigFieldSpec } from '../../components'
import EConfigGroupCard from '../components/EConfigGroupCard.vue'
import type { FormRule } from '../../../index'
import type { ConfigCenterApi } from '..'
import {
  BYTE_UNIT_OPTIONS,
  bytesToHuman,
  formatByteValue,
  humanToBytes,
  pickByteUnit,
  type ByteUnit,
} from '../model/bytes'
import { formatDuration, isByteVolumeField } from '../model/human'
import type { ConfigFieldRow, ConfigGroupBrief, ConfigGroupDetail } from '../model/types'

const props = defineProps<{
  /** 当前应用的配置管理接口。 */
  api: ConfigCenterApi
}>()

const message = useMessage()
const messageBox = useMessageBox()
/** 高级设置默认收着。查询内部参数不和改价、锁定放在同一眼。 */
const advancedOpen = ref(false)
const groups = ref<ConfigGroupBrief[]>([])
const isLoading = ref(false)

const isHelpOpen = ref(false)
const helpGroup = ref<ConfigGroupBrief | null>(null)
const isDialogOpen = ref(false)
/** 当前编辑的场景。详情接口不含作用/场景，卡片列表里已有。 */
const activeGroup = ref<ConfigGroupBrief | null>(null)
const isDetailLoading = ref(false)
const isSaving = ref(false)
const detail = ref<ConfigGroupDetail | null>(null)
const form = ref<Record<string, unknown>>({})
/** 原生 form owner 关联让外部保存按钮和回车只走一次 EForm 提交。 */
const formId = useId()
/** 体积字段当前编辑单位，key = field_key */
const byteUnits = ref<Record<string, ByteUnit>>({})

/** 按级别分节，节内再按种类排卡片。高级组不进这里。 */
const sections = computed(() => {
  const levelMap = new Map<string, { level: string; level_sort: number; groups: ConfigGroupBrief[] }>()
  for (const group of groups.value) {
    if (group.group_advanced) continue
    const level = group.group_level || '其他'
    let section = levelMap.get(level)
    if (!section) {
      section = { level, level_sort: group.level_sort ?? 999, groups: [] }
      levelMap.set(level, section)
    }
    section.groups.push(group)
  }
  const list = [...levelMap.values()].sort((a, b) => a.level_sort - b.level_sort)
  for (const section of list) {
    section.groups.sort((a, b) => (a.kind_sort ?? 0) - (b.kind_sort ?? 0) || a.group_key.localeCompare(b.group_key))
  }
  return list
})

/** 高级组按级别和种类排，折叠区里不再分节标题。 */
const advancedGroups = computed(() =>
  groups.value
    .filter((group) => group.group_advanced)
    .sort((a, b) => a.level_sort - b.level_sort || a.kind_sort - b.kind_sort || a.group_key.localeCompare(b.group_key)),
)

async function loadGroups() {
  isLoading.value = true
  try {
    const res = await props.api.fetchConfigGroups()
    groups.value = res.data.items ?? []
  } finally {
    isLoading.value = false
  }
}

function formatScalar(item: ConfigFieldRow, raw: unknown): string {
  if (raw === '' || raw === null || raw === undefined) return '未设置'
  if (item.unit === '秒' && typeof raw === 'number') return formatDuration(raw)
  if (isByteVolumeField(item.unit, item.field_key) && typeof raw === 'number') return formatByteValue(raw)
  if (item.unit) return `${raw} ${item.unit}`
  return String(raw)
}

function formatRange(item: ConfigFieldRow): string {
  const bits: string[] = [`默认 ${formatScalar(item, item.default_value)}`]
  if (isByteVolumeField(item.unit, item.field_key)) {
    const lo = item.min_value != null ? formatByteValue(item.min_value) : null
    const hi = item.max_value != null ? formatByteValue(item.max_value) : null
    if (lo && hi) bits.push(`范围 ${lo} ~ ${hi}`)
    else if (lo) bits.push(`≥ ${lo}`)
    else if (hi) bits.push(`≤ ${hi}`)
  } else if (item.value_type === 'int' || item.value_type === 'float') {
    if (item.min_value != null && item.max_value != null) bits.push(`[${item.min_value}, ${item.max_value}]`)
    else if (item.min_value != null) bits.push(`≥ ${item.min_value}`)
    else if (item.max_value != null) bits.push(`≤ ${item.max_value}`)
  }
  if (item.max_length != null) bits.push(`最长 ${item.max_length}`)
  if (item.enum_options?.length) bits.push(item.enum_options.join(' / '))
  return bits.join(' · ')
}

/**
 * 把一行配置收成控件描述。字节换算留在页面，控件不认单位表。
 * @param item 组内一行。
 * @returns 控件种类和边界。
 */
function fieldSpec(item: ConfigFieldRow): ConfigFieldSpec {
  if (item.unit === '秒' && (item.value_type === 'int' || item.value_type === 'float')) {
    return { kind: 'duration', min: item.min_value, max: item.max_value }
  }
  if (item.unit === '日期') {
    return { kind: 'date', required: item.required }
  }
  if (isByteVolumeField(item.unit, item.field_key)) {
    const unit = byteUnits.value[item.field_key] ?? 'MB'
    return {
      kind: 'byte',
      min: item.min_value,
      max: item.max_value,
      precision: unit === 'B' ? 0 : 2,
      unitOptions: BYTE_UNIT_OPTIONS,
      fromBytes: (bytes, nextUnit) => bytesToHuman(bytes, nextUnit as ByteUnit),
      toBytes: (amount, nextUnit) => humanToBytes(amount, nextUnit as ByteUnit),
    }
  }
  if (item.value_type === 'enum') {
    return {
      kind: 'enum',
      options: (item.enum_options ?? []).map((option) => ({ label: option, value: option })),
    }
  }
  if (item.value_type === 'int' || item.value_type === 'float' || item.value_type === 'bool') {
    return { kind: item.value_type, min: item.min_value, max: item.max_value }
  }
  return { kind: 'string', maxLength: item.max_length }
}

/**
 * 换体积单位。只改显示刻度，已存字节不动。
 * @param fieldKey 字段名。示例：``'max_estimated_bytes'``。
 * @param unit 下拉值。不是 B/KB/MB/GB 时忽略。
 */
function setByteUnit(fieldKey: string, unit: string) {
  if (unit !== 'B' && unit !== 'KB' && unit !== 'MB' && unit !== 'GB') return
  byteUnits.value[fieldKey] = unit
}

const formRules = computed((): Record<string, FormRule | FormRule[]> => {
  const result: Record<string, FormRule | FormRule[]> = {}
  for (const item of detail.value?.items ?? []) {
    const rules: FormRule[] = []
    if (item.required && item.value_type !== 'bool') {
      rules.push({ required: true, message: `请填写${item.label}`, trigger: 'blur' })
    }
    if (item.value_type === 'string' && item.max_length != null) {
      rules.push({ max: item.max_length, message: `最多 ${item.max_length} 个字符`, trigger: 'blur' })
    }
    if (!isByteVolumeField(item.unit, item.field_key) && (item.value_type === 'int' || item.value_type === 'float')) {
      if (item.min_value != null) {
        rules.push({ min: item.min_value, message: `不能小于 ${item.min_value}`, trigger: 'change' })
      }
      if (item.max_value != null) {
        rules.push({ max: item.max_value, message: `不能大于 ${item.max_value}`, trigger: 'change' })
      }
    }
    if (rules.length > 0) result[item.field_key] = rules
  }
  return result
})

function openHelp(group: ConfigGroupBrief) {
  helpGroup.value = group
  isHelpOpen.value = true
}

async function openGroup(group: ConfigGroupBrief) {
  activeGroup.value = group
  isDialogOpen.value = true
  isDetailLoading.value = true
  detail.value = null
  form.value = {}
  try {
    const res = await props.api.fetchConfigGroup(group.group_key)
    detail.value = res.data
    const next: Record<string, unknown> = {}
    const units: Record<string, ByteUnit> = {}
    for (const item of res.data.items) {
      next[item.field_key] = item.value
      if (isByteVolumeField(item.unit, item.field_key) && typeof item.value === 'number') {
        units[item.field_key] = pickByteUnit(item.value)
      }
    }
    form.value = next
    byteUnits.value = units
  } catch {
    message.error('加载配置失败')
    isDialogOpen.value = false
  } finally {
    isDetailLoading.value = false
  }
}

async function applyDefaults() {
  if (!detail.value) return
  const choice = await messageBox.confirm('这一组会填回默认值，还没有保存。', '恢复默认')
  if (choice !== 'confirm') return
  const next: Record<string, unknown> = {}
  const units: Record<string, ByteUnit> = {}
  for (const item of detail.value.items) {
    next[item.field_key] = item.default_value
    if (isByteVolumeField(item.unit, item.field_key) && typeof item.default_value === 'number') {
      units[item.field_key] = pickByteUnit(item.default_value)
    }
  }
  form.value = next
  byteUnits.value = units
}

/** 原生表单提交和弹层确认共享保存逻辑；新旧值比较仍由配置中心负责。 */
async function saveValidatedConfig() {
  if (isSaving.value || !detail.value) return
  // 二次确认也属于一次提交，等待用户选择期间不能再打开第二份确认框。
  isSaving.value = true
  try {
    const changes = detail.value.items
      .filter((item) => !Object.is(form.value[item.field_key], item.value))
      .map((item) => ({ field_key: item.field_key, value: form.value[item.field_key] }))
    if (changes.length === 0) {
      message.success('没有改动')
      isDialogOpen.value = false
      return
    }
    if (activeGroup.value?.confirm_on_save) {
      const choice = await messageBox.confirm(
        activeGroup.value.group_impact || '这项会影响正在使用的人。',
        `保存${activeGroup.value.group_title}`,
      )
      if (choice !== 'confirm') return
    }
    await props.api.updateConfigGroup(detail.value.group_key, changes)
    message.success('保存成功')
    isDialogOpen.value = false
    await loadGroups()
  } catch {
    message.error('保存失败')
  } finally {
    isSaving.value = false
  }
}

onMounted(loadGroups)
</script>

<template>
  <div class="flex h-full min-h-0 flex-col gap-4 p-1">
    <p class="text-sm text-muted-foreground">改完立即生效。价格、登录和版本在上面，查询内部参数在高级设置里。</p>
    <EEmpty v-if="!isLoading && groups.length === 0" description="还没有可改的配置" />
    <div v-else class="flex flex-col gap-8">
      <section v-for="section in sections" :key="section.level" class="flex flex-col gap-4">
        <h2 class="text-base font-semibold">{{ section.level }}</h2>
        <div class="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-3">
          <EConfigGroupCard
            v-for="group in section.groups"
            :key="group.group_key"
            :group="group"
            @open="openGroup(group)"
            @help="openHelp(group)"
          />
        </div>
      </section>
      <section v-if="advancedGroups.length > 0" class="flex flex-col gap-4">
        <div class="flex flex-wrap items-center gap-4">
          <EButton variant="outline" size="sm" type="button" data-testid="config-advanced" @click="advancedOpen = !advancedOpen">
            {{ advancedOpen ? '收起高级设置' : `高级设置（${advancedGroups.length}）` }}
          </EButton>
          <p class="text-sm text-muted-foreground">查询和缓存的内部参数。拿不准就不要改。</p>
        </div>
        <div v-if="advancedOpen" class="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-3">
          <EConfigGroupCard
            v-for="group in advancedGroups"
            :key="group.group_key"
            :group="group"
            @open="openGroup(group)"
            @help="openHelp(group)"
          />
        </div>
      </section>
    </div>

    <EDialog
      v-model:open="isHelpOpen"
      :title="helpGroup?.group_title ?? '说明'"
      max-width="32rem"
    >
      <div class="space-y-4 text-sm">
        <div>
          <p class="font-medium">作用</p>
          <p class="mt-1 text-muted-foreground">{{ helpGroup?.group_purpose }}</p>
        </div>
        <div>
          <p class="font-medium">场景</p>
          <p class="mt-1 text-muted-foreground">{{ helpGroup?.group_scene }}</p>
        </div>
        <div>
          <p class="font-medium">影响</p>
          <p class="mt-1 text-muted-foreground">{{ helpGroup?.group_impact }}</p>
        </div>
      </div>
    </EDialog>

    <EFormDialog
      v-model:open="isDialogOpen"
      :title="detail?.group_title ?? '配置'"
      :description="detail?.group_description"
      size="40rem"
      :loading="isSaving"
      :confirm-disabled="isDetailLoading || !detail"
      confirm-text="保存"
      :form="formId"
    >
      <div v-if="activeGroup" class="mb-4 space-y-2 rounded-md bg-muted/40 px-4 py-2 text-sm">
        <p><span class="font-medium">作用</span> {{ activeGroup.group_purpose }}</p>
        <p><span class="font-medium">场景</span> {{ activeGroup.group_scene }}</p>
        <p v-if="activeGroup.group_impact"><span class="font-medium">影响</span> {{ activeGroup.group_impact }}</p>
      </div>
      <div v-if="isDetailLoading" class="flex justify-center py-8">
        <ESpinner />
      </div>
      <EForm
        v-else-if="detail"
        :id="formId"
        :model="form"
        :rules="formRules"
        :disabled="isSaving"
        label-position="top"
        class="max-h-[60vh] space-y-4 overflow-y-auto p-1"
        @submit="saveValidatedConfig"
      >
        <EFormItem
          v-for="item in detail.items"
          :key="item.field_key"
          :label="item.label"
          :prop="item.field_key"
          :required="item.required"
        >
          <EConfigFieldControl
            v-model="form[item.field_key]"
            :unit="byteUnits[item.field_key]"
            :spec="fieldSpec(item)"
            @update:unit="(unit: string) => setByteUnit(item.field_key, unit)"
          />
          <p v-if="item.help" class="mt-1 text-xs text-muted-foreground">{{ item.help }}</p>
          <p class="mt-1 text-xs text-muted-foreground">{{ formatRange(item) }}</p>
        </EFormItem>
      </EForm>
      <template #footer-leading>
          <EButton variant="outline" :disabled="isSaving || isDetailLoading || !detail" @click="applyDefaults">
            恢复默认
          </EButton>
      </template>
    </EFormDialog>
  </div>
</template>
