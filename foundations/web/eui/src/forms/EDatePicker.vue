<script setup lang="ts">
import { CalendarDate, getLocalTimeZone, today, type DateValue } from '@internationalized/date'
import { CalendarDays, X } from 'lucide-vue-next'
import { computed, nextTick, ref, watch, watchPostEffect, type HTMLAttributes } from 'vue'
import { useBlueLocale } from '../core/locale'
import { Calendar } from '../ui/calendar'
import { InputGroup, InputGroupAddon, InputGroupButton, InputGroupInput } from '../ui/input-group'
import { Popover, PopoverAnchor, PopoverContent, PopoverTrigger } from '../ui/popover'
import { useFieldAttrs } from './fields'

defineOptions({ inheritAttrs: false })
/** 本地日历日按 YYYY-MM-DD 读写。min、max 含边界，disabledDate 按本地日期判断。 */
const props = defineProps<{
  modelValue?: string
  min?: string
  max?: string
  /** 以 min 或 1970-01-01 为起点的日历日间隔。 */
  step?: number | string
  disabledDate?: (date: Date) => boolean
  clearable?: boolean
  disabled?: boolean
  readonly?: boolean
  placeholder?: string
  class?: HTMLAttributes['class']
  style?: HTMLAttributes['style']
}>()
const emit = defineEmits<{ 'update:modelValue': [value: string | undefined], change: [event: Event] }>()
const { locale, t } = useBlueLocale()
const field = useFieldAttrs()
const open = ref(false)
const input = ref<InstanceType<typeof InputGroupInput>>()
const draft = ref('')
const locked = computed(() => props.disabled || props.readonly)
watch(locked, value => { if (value) open.value = false })
watch(() => props.modelValue, value => { draft.value = value?.slice(0, 10) ?? '' }, { immediate: true })

function parse(value?: string) {
  if (!value || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return
  const [year, month, day] = value.split('-').map(Number)
  const date = new CalendarDate(year, month, day)
  // CalendarDate 会把越界值自动截到月底，手输时需要拒绝这类日期。
  return date.toString() === value ? date : undefined
}
const min = computed(() => parse(props.min))
const max = computed(() => parse(props.max))
const selected = computed(() => parse(draft.value))
const stepBase = computed(() => min.value ?? new CalendarDate(1970, 1, 1))
function unavailable(date: DateValue) {
  const days = Number(props.step)
  if (Number.isInteger(days) && days > 1 && stepBase.value.compare(date) % days !== 0) return true
  return props.disabledDate?.(date.toDate(getLocalTimeZone())) ?? false
}
const invalid = computed(() => {
  const date = selected.value
  if (!date) return !!draft.value
  return !!((min.value && date.compare(min.value) < 0) || (max.value && date.compare(max.value) > 0) || unavailable(date))
})
// 区间编辑时，另一端需要知道当前草稿能否参与提交。
defineExpose({ invalid })
const placeholderDate = computed(() => {
  const date = selected.value ?? today(getLocalTimeZone())
  if (min.value && date.compare(min.value) < 0) return min.value
  if (max.value && date.compare(max.value) > 0) return max.value
  return date
})
watchPostEffect(() => {
  input.value?.$el.setCustomValidity(invalid.value ? t('请输入有效且可选的日期', 'Enter a valid, available date') : '')
})

function update(value: string) {
  draft.value = value
  if (!invalid.value) emit('update:modelValue', props.clearable && !value ? undefined : value)
}
async function choose(date?: DateValue) {
  open.value = false
  update(date?.toString() ?? '')
  await nextTick()
  input.value?.$el.dispatchEvent(new Event('change', { bubbles: true }))
}
</script>

<template>
  <Popover v-model:open="open">
    <PopoverAnchor as-child>
      <InputGroup :class="props.class" :style="props.style">
        <InputGroupInput ref="input" :lang="locale" :aria-label="t('请选择日期', 'Choose date')"
          :placeholder="placeholder ?? 'YYYY-MM-DD'" :size="11" maxlength="10"
          v-bind="{ ...field, ...$attrs }" :aria-invalid="invalid || field['aria-invalid'] || $attrs['aria-invalid']"
          type="text" :disabled="disabled" :readonly="readonly" :model-value="draft"
          @input="update(($event.target as HTMLInputElement).value)"
          @change="!invalid && emit('change', $event)" @keydown.alt.down.prevent="!locked && (open = true)" />
        <InputGroupAddon align="inline-end">
          <InputGroupButton v-if="clearable && draft" type="button" size="icon-xs" :disabled="locked"
            :aria-label="t('清空日期', 'Clear date')" @click="choose()"><X /></InputGroupButton>
          <PopoverTrigger as-child>
            <InputGroupButton type="button" size="icon-xs" :disabled="locked"
              :aria-label="t('打开日历', 'Open calendar')"><CalendarDays /></InputGroupButton>
          </PopoverTrigger>
        </InputGroupAddon>
      </InputGroup>
    </PopoverAnchor>
    <PopoverContent align="start" class="w-auto p-0" :aria-label="t('选择日期', 'Select date')">
      <Calendar :locale="locale" :model-value="selected" :default-placeholder="placeholderDate"
        :min-value="min" :max-value="max" :is-date-disabled="unavailable"
        initial-focus prevent-deselect @update:model-value="choose" />
    </PopoverContent>
  </Popover>
</template>
