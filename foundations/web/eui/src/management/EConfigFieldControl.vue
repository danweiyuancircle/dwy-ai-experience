<!--
  按字段种类画一个控件。
  字节值对外仍是字节数。单位只影响输入框里的数字，换单位不改已存的字节。
  换算函数由页面传入，这里不认 B/KB/MB。
-->
<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { EDatePicker, EInput, ENumberField, ESelect, ESwitch } from '../core/index'
import type { ConfigFieldSpec } from '../admin/components/config-field/types'

import { useBlueLocale } from '../core/locale'
import { DURATION_DIV, pickDurationUnit } from './duration'

const { t } = useBlueLocale()
defineOptions({ name: 'EConfigFieldControl' })

const props = defineProps<{
  /** 当前存的值。byte 时是字节数。示例：``524288000``。 */
  modelValue: unknown
  /** 控件描述。 */
  spec: ConfigFieldSpec
  /**
   * 字节字段当前单位。
   * 别的种类忽略。没传时按 MB 显示。示例：``'MB'``。
   */
  unit?: string
}>()

const durationOptions = computed(() => [
  { label: t('秒', 'Seconds'), value: '秒' },
  { label: t('分钟', 'Minutes'), value: '分钟' },
  { label: t('小时', 'Hours'), value: '小时' },
  { label: t('天', 'Days'), value: '天' },
])

/** 时长当前单位。外部整值替换（恢复默认）才重选，避免用户刚换的单位被弹回去。 */
const durationUnit = ref('秒')
let durationFromInput = false

watch(
  () => props.modelValue,
  (value) => {
    if (props.spec.kind !== 'duration') return
    if (durationFromInput) {
      durationFromInput = false
      return
    }
    if (typeof value === 'number') durationUnit.value = pickDurationUnit(value)
  },
  { immediate: true },
)

const emit = defineEmits<{
  /** 存盘值变化。byte 时仍是字节。 */
  'update:modelValue': [value: unknown]
  /** 字节单位变化。不改已存字节。 */
  'update:unit': [unit: string]
}>()

/** 父级还没写入单位时按 MB，和配置页原来的默认一致。 */
const activeUnit = computed(() => props.unit || 'MB')

/** 换算齐了才按体积画。缺函数时退回普通数字，避免静默把字节当 MB。 */
const isByte = computed(() =>
  props.spec.kind === 'byte' && props.spec.fromBytes !== undefined && props.spec.toBytes !== undefined,
)

/** 体积框里给用户看的数字。 */
const byteAmount = computed(() => {
  const fromBytes = props.spec.fromBytes
  if (!fromBytes) return 0
  return fromBytes(Number(props.modelValue ?? 0), activeUnit.value)
})

/**
 * 上下限从字节换到当前单位。没写界限就不管。
 * @param bytes 字节界限。空表示没有这一端。
 * @returns 当前单位下的数字。没有界限时是 undefined。
 */
function byteBound(bytes: number | null | undefined): number | undefined {
  const fromBytes = props.spec.fromBytes
  if (bytes == null || !fromBytes) return undefined
  return fromBytes(bytes, activeUnit.value)
}

/**
 * 体积框改数字。写回的是字节。
 * @param amount 当前单位下的数字。清空按 0。
 */
function onByteAmount(amount: number | undefined) {
  const toBytes = props.spec.toBytes
  if (!toBytes) return
  emit('update:modelValue', toBytes(Number(amount ?? 0), activeUnit.value))
}

/**
 * 换单位。只改显示刻度，已存字节不动。
 * @param unit 下拉值。多选和空值忽略。
 */
function onUnit(unit: string | number | (string | number)[] | undefined) {
  if (typeof unit !== 'string' || unit === '') return
  emit('update:unit', unit)
}

/**
 * 枚举改值。下拉只认单个字符串。
 * @param value 选中项。
 */
function onEnum(value: string | number | (string | number)[] | undefined) {
  if (typeof value !== 'string' && typeof value !== 'number') return
  emit('update:modelValue', String(value))
}

/**
 * 文本框收成字符串。
 * @param value 输入值。
 */
function onText(value: string | number) {
  emit('update:modelValue', String(value ?? ''))
}

/** 时长框里给用户看的数字。 */
const durationAmount = computed(() => {
  const div = DURATION_DIV[durationUnit.value] ?? 1
  return Number(props.modelValue ?? 0) / div
})

/**
 * 上下限从秒换到当前单位。
 * @param seconds 秒。空表示没有这一端。
 * @returns 当前单位下的数字。
 */
function durationBound(seconds: number | null | undefined): number | undefined {
  if (seconds == null) return undefined
  const div = DURATION_DIV[durationUnit.value] ?? 1
  return seconds / div
}

const displayMin = computed(() => isByte.value ? byteBound(props.spec.min) : durationBound(props.spec.min))
// 原生 number 从 min 起算步长。300 秒换算为小时后不能让 0.0833… 成为每次输入的偏移量。
const displayStep = computed(() => {
  if (!isByte.value && durationUnit.value === '秒') return 1
  const min = displayMin.value
  return min != null && Number(min.toFixed(2)) !== min ? 'any' : 0.01
})

/**
 * 时长改数字。写回的是秒。
 * @param amount 当前单位下的数字。清空按 0。
 */
function onDurationAmount(amount: number | undefined) {
  const div = DURATION_DIV[durationUnit.value] ?? 1
  durationFromInput = true
  emit('update:modelValue', Math.round(Number(amount ?? 0) * div))
}

/**
 * 换时长单位。不改已存的秒。
 * @param unit 下拉值。
 */
function onDurationUnit(unit: string | number | (string | number)[] | undefined) {
  if (typeof unit !== 'string' || !(unit in DURATION_DIV)) return
  durationUnit.value = unit
}

/**
 * 日期。清空写成空串，单日以外的值忽略。
 * @param value 日期控件的值。
 */
function onDate(value: string | [string, string] | undefined) {
  if (Array.isArray(value)) return
  emit('update:modelValue', value ?? '')
}
</script>


<template>
  <div v-if="isByte || spec.kind === 'duration'" class="flex min-w-0 gap-2">
    <ENumberField class="min-w-0 flex-1" :model-value="isByte ? byteAmount : durationAmount"
      :min="displayMin"
      :max="isByte ? byteBound(spec.max) : durationBound(spec.max)"
      :precision="isByte ? spec.precision ?? 2 : durationUnit === '秒' ? 0 : 2"
      :step="displayStep"
      @update:model-value="isByte ? onByteAmount($event) : onDurationAmount($event)" />
    <ESelect class="w-24" :aria-label="t('单位', 'Unit')" :model-value="isByte ? activeUnit : durationUnit"
      :options="isByte ? spec.unitOptions ?? [] : durationOptions"
      @update:model-value="isByte ? onUnit($event) : onDurationUnit($event)" />
  </div>
  <ESwitch v-else-if="spec.kind === 'bool'" :model-value="Boolean(modelValue)" @update:model-value="emit('update:modelValue', $event)" />
  <EDatePicker v-else-if="spec.kind === 'date'" :model-value="typeof modelValue === 'string' ? modelValue : undefined"
    :clearable="!spec.required" @update:model-value="onDate" />
  <ESelect v-else-if="spec.kind === 'enum'" :model-value="String(modelValue ?? '')" :options="spec.options ?? []" @update:model-value="onEnum" />
  <ENumberField v-else-if="['int', 'float', 'byte'].includes(spec.kind)" :model-value="typeof modelValue === 'number' ? modelValue : undefined"
    :min="spec.min ?? undefined" :max="spec.max ?? undefined" :precision="spec.kind === 'float' ? 2 : 0"
    :step="spec.kind === 'float' ? 0.01 : 1" @update:model-value="emit('update:modelValue', $event)" />
  <EInput v-else :model-value="String(modelValue ?? '')" :maxlength="spec.maxLength ?? undefined" @update:model-value="onText" />
</template>
