<script setup lang="ts">
import { useBlueLocale } from '../../core/locale'
import { computed, ref, watch } from 'vue'
import { EDatePicker } from '../../forms'
import type { SegmentedOption } from '../../components/segmented/types'
import ESegmented from '../../components/segmented/ESegmented.vue'
/** 仅提交完整有效的区间。清空任意一端时以 null 解除整个区间。 */
const props = defineProps<{ label?: string; preset: string; presets: SegmentedOption[]; range?: [string, string] | null; disabledDate?: (date: Date) => boolean }>()
const emit = defineEmits<{ 'update:preset': [value: string]; 'update:range': [value: [string, string] | null] }>()
const pickers = ref<InstanceType<typeof EDatePicker>[]>([])
const dates = ref<string[]>([])
const { t } = useBlueLocale()
watch([() => props.range, () => props.preset], ([range]) => {
  dates.value = range ? [...range] : ['', '']
}, { immediate: true })
const error = computed(() => {
  if (dates.value.some(value => value && props.disabledDate?.(new Date(value + 'T00:00:00')))) return t('日期超出可查询范围', 'Date is outside the allowed range')
  const [start, end] = dates.value
  return end && start > end ? t('开始日期不能晚于结束日期', 'Start date cannot be after the end date') : ''
})
function change(index: number, value?: string) {
  if (!value) {
    dates.value = ['', '']
    if (props.range) emit('update:range', null)
    return
  }
  dates.value[index] = value
  const [start, end] = dates.value
  if (start && end && !error.value && !pickers.value.some(picker => picker.invalid)) emit('update:range', [start, end])
}
</script>
<template>
  <div class="contents">
    <ESegmented :label="label" :model-value="preset" :options="presets" @update:model-value="emit('update:preset', $event)" />
    <EDatePicker v-for="(part, i) in [t('开始日期', 'Start date'), t('结束日期', 'End date')]" :key="preset + i" ref="pickers"
      class="w-auto" :model-value="dates[i]" :aria-label="part" :placeholder="part" :disabled-date="disabledDate"
      clearable @update:model-value="change(i, $event)" />
    <span v-if="error" class="text-sm text-destructive" role="alert">{{ error }}</span>
  </div>
</template>
