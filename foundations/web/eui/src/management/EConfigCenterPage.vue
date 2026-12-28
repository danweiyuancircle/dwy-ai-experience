<!--
  配置中心每行对应一个可独立保存的配置组，编辑时加载详情。
  控件只看行上的 value_type。谁能进这个页由宿主路由决定。
-->
<script setup lang="ts">
import { computed, onMounted, ref, useId } from 'vue'
import {
  EButton,
  EDialog,
  EBadge,
  EEmpty,
  EForm,
  EFormDialog,
  EFormItem,
  ESpinner,
  useMessage,
  useMessageBox,
} from '../core/index'
import { EPageTable } from '../admin/components/paged-table'
import EListToolbar from '../admin/components/list-toolbar/EListToolbar.vue'
import { useLocalList } from '../admin/composables'
import EConfigFieldControl from './EConfigFieldControl.vue'
import type { ConfigFieldSpec } from '../admin/components/config-field/types'
import { formatBy } from '../kit'
import ERecordActions from '../admin/blocks/ERecordActions.vue'
import type { FormRule, TableColumn } from '../types'
import type { ConfigCenterApi } from '../admin/config'
import {
  BYTE_UNIT_OPTIONS,
  bytesToHuman,
  formatByteValue,
  humanToBytes,
  pickByteUnit,
  type ByteUnit,
} from '../admin/config/model/bytes'
import { isByteVolumeField } from '../admin/config/model/human'
import { DURATION_DIV, pickDurationUnit } from './duration'
import type { ConfigFieldRow, ConfigGroupBrief, ConfigGroupDetail } from '../admin/config/model/types'

import { useBlueLocale } from '../core/locale'

const { t, locale } = useBlueLocale()
const props = defineProps<{
  /** 当前应用的配置管理接口。 */
  api: ConfigCenterApi
}>()

const message = useMessage()
const messageBox = useMessageBox()
const groups = ref<ConfigGroupBrief[]>([])
const isLoading = ref(false)

const isHelpOpen = ref(false)
const helpGroup = ref<ConfigGroupBrief | null>(null)
const isDialogOpen = ref(false)
/** 详情接口不含作用和场景，编辑时保留列表里的说明。 */
const activeGroup = ref<ConfigGroupBrief | null>(null)
const isDetailLoading = ref(false)
const isSaving = ref(false)
const detail = ref<ConfigGroupDetail | null>(null)
const form = ref<Record<string, unknown>>({})
/** 原生 form owner 关联让外部保存按钮和回车只走一次 EForm 提交。 */
const formId = useId()
/** 体积字段当前编辑单位，key = field_key */
const byteUnits = ref<Record<string, ByteUnit>>({})

const sortedGroups = computed(() => [...groups.value].sort((a, b) =>
  Number(!!a.group_advanced) - Number(!!b.group_advanced)
  || a.level_sort - b.level_sort || a.kind_sort - b.kind_sort || a.group_key.localeCompare(b.group_key),
))

function category(group: ConfigGroupBrief) {
  return group.group_advanced ? t('高级设置', 'Advanced settings') : group.group_level || t('其他', 'Other')
}

const { table, keyword, search } = useLocalList(sortedGroups, group =>
  [group.group_title, category(group), group.group_level, group.group_kind, group.group_key].join(' '),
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
  if (raw === '' || raw === null || raw === undefined) return t('未设置', 'Not set')
  if (item.unit === '秒' && typeof raw === 'number') {
    const unit = pickDurationUnit(raw)
    const units = { 秒: 's', 分钟: 'min', 小时: 'h', 天: 'd' }
    return `${raw / DURATION_DIV[unit]} ${t(unit, units[unit])}`
  }
  if (isByteVolumeField(item.unit, item.field_key) && typeof raw === 'number') return formatByteValue(raw)
  if (item.unit) return `${raw} ${item.unit}`
  return String(raw)
}

function formatRange(item: ConfigFieldRow): string {
  const bits: string[] = [`${t('默认', 'Default')} ${formatScalar(item, item.default_value)}`]
  if (isByteVolumeField(item.unit, item.field_key)) {
    const lo = item.min_value != null ? formatByteValue(item.min_value) : null
    const hi = item.max_value != null ? formatByteValue(item.max_value) : null
    if (lo && hi) bits.push(`${t('范围', 'Range')} ${lo} ~ ${hi}`)
    else if (lo) bits.push(`≥ ${lo}`)
    else if (hi) bits.push(`≤ ${hi}`)
  } else if (item.value_type === 'int' || item.value_type === 'float') {
    if (item.min_value != null && item.max_value != null) bits.push(`[${item.min_value}, ${item.max_value}]`)
    else if (item.min_value != null) bits.push(`≥ ${item.min_value}`)
    else if (item.max_value != null) bits.push(`≤ ${item.max_value}`)
  }
  if (item.max_length != null) bits.push(`${t('最长', 'Max length')} ${item.max_length}`)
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
      rules.push({ required: true, message: t(`请填写${item.label}`, `Enter ${item.label}`), trigger: 'blur' })
    }
    if (item.value_type === 'string' && item.max_length != null) {
      rules.push({ max: item.max_length, message: t(`最多 ${item.max_length} 个字符`, `Up to ${item.max_length} characters`), trigger: 'blur' })
    }
    if (!isByteVolumeField(item.unit, item.field_key) && (item.value_type === 'int' || item.value_type === 'float')) {
      if (item.min_value != null) {
        rules.push({ min: item.min_value, message: t(`不能小于 ${item.min_value}`, `Must be at least ${item.min_value}`), trigger: 'change' })
      }
      if (item.max_value != null) {
        rules.push({ max: item.max_value, message: t(`不能大于 ${item.max_value}`, `Must be at most ${item.max_value}`), trigger: 'change' })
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
    message.error(t('加载配置失败', 'Failed to load settings'))
    isDialogOpen.value = false
  } finally {
    isDetailLoading.value = false
  }
}

async function applyDefaults() {
  if (!detail.value) return
  const choice = await messageBox.confirm(t('这一组会填回默认值，还没有保存。', 'Restore the default values for this group? Changes will not be saved yet.'), t('恢复默认', 'Restore defaults'))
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
      message.success(t('没有改动', 'No changes'))
      isDialogOpen.value = false
      return
    }
    if (activeGroup.value?.confirm_on_save) {
      const choice = await messageBox.confirm(
        activeGroup.value.group_impact || t('这项会影响正在使用的人。', 'This change affects current users.'),
        t(`保存${activeGroup.value.group_title}`, `Save ${activeGroup.value.group_title}`),
      )
      if (choice !== 'confirm') return
    }
    await props.api.updateConfigGroup(detail.value.group_key, changes)
    message.success(t('保存成功', 'Saved'))
    isDialogOpen.value = false
    await loadGroups()
  } catch {
    message.error(t('保存失败', 'Failed to save'))
  } finally {
    isSaving.value = false
  }
}

onMounted(loadGroups)
const columns = computed<TableColumn[]>(() => [
  { key: 'group_title', title: t('配置名称', 'Setting') },
  { key: 'group_level', title: t('分类', 'Category') },
  { key: 'highlights', title: t('当前值', 'Current values') },
  ...(groups.value.some(group => group.updated_at)
    ? [{ key: 'updated_at', title: t('更新时间', 'Updated') }] : []),
  { key: 'actions', title: t('操作', 'Actions'), width: 120 },
])
</script>

<template>
  <div class="flex h-full min-h-0 min-w-0 flex-col p-1">
    <EPageTable v-bind="table" class="flex-1" mobile-layout="stack" row-key="group_key"
      :columns="columns" :loading="isLoading">
      <template #toolbar>
        <EListToolbar v-model="keyword" :placeholder="t('配置名称或分类', 'Setting or category')" :maxlength="160" :loading="isLoading" @search="search" />
      </template>
      <template #empty>
        <EEmpty :title="table.filtered ? t('没有匹配的配置', 'No matching settings') : t('还没有可改的配置', 'No settings available')" />
      </template>
      <template #cell-group_level="{ row }">{{ category(row) }}</template>
      <template #cell-highlights="{ row }">
        <div v-if="row.highlights?.length" class="flex min-w-0 flex-wrap gap-x-4 gap-y-1 whitespace-normal [overflow-wrap:anywhere]">
          <span v-for="item in row.highlights" :key="item.label">
            <span class="mr-1 text-muted-foreground">{{ item.label }}</span>{{ item.text }}
          </span>
        </div>
        <span v-else>{{ row.item_count.toLocaleString(locale) }} {{ t('项', row.item_count === 1 ? 'item' : 'items') }}</span>
      </template>
      <template #cell-updated_at="{ row }">
        {{ row.updated_at ? formatBy(row.updated_at, t('YYYY-MM-DD HH:mm:ss', 'MM/DD/YYYY HH:mm:ss')) : '—' }}
      </template>
      <template #cell-actions="{ row }">
        <ERecordActions v-slot="{ button }">
          <EButton v-bind="button" :aria-label="t('编辑', 'Edit ') + row.group_title"
            @click="openGroup(row)">{{ t('编辑', 'Edit') }}</EButton>
          <EButton v-bind="button" data-testid="config-group-help"
            :aria-label="row.group_title + t('说明', ' details')" @click="openHelp(row)">{{ t('说明', 'Details') }}</EButton>
        </ERecordActions>
      </template>
    </EPageTable>
    <EDialog v-model:open="isHelpOpen" :title="helpGroup?.group_title">
      <div v-if="helpGroup" class="space-y-3 text-sm">
        <p v-if="helpGroup.group_description">{{ helpGroup.group_description }}</p>
        <div class="flex items-center gap-2 text-muted-foreground">
          <EBadge v-if="helpGroup.group_kind" variant="secondary">{{ helpGroup.group_kind }}</EBadge>
          {{ helpGroup.item_count.toLocaleString(locale) }} {{ t('项', helpGroup.item_count === 1 ? 'item' : 'items') }}
        </div>
        <p>{{ t('作用', 'Purpose') }} {{ helpGroup.group_purpose }}</p>
        <p>{{ t('场景', 'Usage') }} {{ helpGroup.group_scene }}</p>
        <p v-if="helpGroup.group_impact">{{ t('影响', 'Impact') }} {{ helpGroup.group_impact }}</p>
      </div>
    </EDialog>
    <EFormDialog v-model:open="isDialogOpen" :title="detail?.group_title ?? t('配置', 'Settings')" size="40rem"
      :description="detail?.group_description" :loading="isSaving" :form="formId" :confirm-text="t('保存', 'Save')"
      :confirm-disabled="isDetailLoading || !detail">
      <ESpinner v-if="isDetailLoading" />
      <EForm v-else-if="detail" :id="formId" :model="form" :rules="formRules" :disabled="isSaving"
        class="max-h-[60vh] overflow-auto p-1" @submit="saveValidatedConfig">
        <div v-if="activeGroup" class="space-y-1 rounded-md bg-muted p-3 text-sm">
          <p>{{ t('作用', 'Purpose') }} {{ activeGroup.group_purpose }}</p>
          <p>{{ t('场景', 'Usage') }} {{ activeGroup.group_scene }}</p>
          <p v-if="activeGroup.group_impact">{{ t('影响', 'Impact') }} {{ activeGroup.group_impact }}</p>
        </div>
        <EFormItem v-for="item in detail.items" :key="item.field_key" :prop="item.field_key" :label="item.label" :required="item.required">
          <EConfigFieldControl v-model="form[item.field_key]" :spec="fieldSpec(item)" :unit="byteUnits[item.field_key]"
            @update:unit="setByteUnit(item.field_key, $event)" />
          <p class="text-xs text-muted-foreground">{{ item.help }} {{ formatRange(item) }}</p>
        </EFormItem>
      </EForm>
      <template #footer-leading>
        <EButton class="mr-auto" variant="outline" :disabled="isSaving || isDetailLoading || !detail" @click="applyDefaults">{{ t('恢复默认', 'Restore defaults') }}</EButton>
      </template>
    </EFormDialog>
  </div>
</template>
