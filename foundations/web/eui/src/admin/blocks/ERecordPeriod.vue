<script setup lang="ts">
import { useBlueLocale } from '../../core/locale'
import { computed, nextTick, ref, watch } from 'vue'
import { EDatePicker } from '../../forms'
import type { SegmentedOption } from '../components/segmented-filter/types'
import ESegmentedFilter from './ESegmentedFilter.vue'
/** 快捷档与手选区间分开发送，只提交完整起止日期。 */
const props = defineProps<{ label?: string; preset: string; presets: SegmentedOption[]; range?: [string, string] | null; disabledDate?: (date: Date) => boolean }>()
const emit = defineEmits<{ 'update:preset': [value: string]; 'update:range': [value: [string, string]] }>()
const dates = ref<string[]>([])
const { t } = useBlueLocale()
watch(() => props.range, range => { dates.value = range ? [...range] : ['', ''] }, { immediate: true })
const error = computed(() => {
  if (dates.value.some(value => value && props.disabledDate?.(new Date(value + 'T00:00:00')))) return t('日期超出可查询范围', 'Date is outside the allowed range')
  const [start, end] = dates.value
  return end && start > end ? t('开始日期不能晚于结束日期', 'Start date cannot be after the end date') : ''
})
async function change() {
  // 原生 change 和 input 同帧触发时，先等上游输入框同步 v-model。
  await nextTick()
  const [start, end] = dates.value
  if (start && end && !error.value) emit('update:range', [start, end])
}
</script>
<template>
  <div class="contents">
    <ESegmentedFilter :label="label" :model-value="preset" :options="presets" @update:model-value="emit('update:preset', $event)" />
    <EDatePicker v-for="(part, i) in [t('开始日期', 'Start date'), t('结束日期', 'End date')]" :key="i" v-model="dates[i]"
      class="w-auto" required :aria-label="part" :clearable="false" @change="change" />
    <span v-if="error" class="text-sm text-destructive" role="alert">{{ error }}</span>
  </div>
</template>
