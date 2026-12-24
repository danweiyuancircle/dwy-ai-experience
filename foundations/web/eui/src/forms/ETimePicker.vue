<script setup lang="ts">
import { Clock, X } from 'lucide-vue-next'
import { computed, nextTick, ref, watch, watchPostEffect, type HTMLAttributes } from 'vue'
import { useBlueLocale } from '../core/locale'
import { InputGroup, InputGroupAddon, InputGroupButton, InputGroupInput } from '../ui/input-group'
import { Popover, PopoverAnchor, PopoverContent, PopoverTrigger } from '../ui/popover'
import { ToggleGroup, ToggleGroupItem } from '../ui/toggle-group'
import { useFieldAttrs } from './fields'

defineOptions({ inheritAttrs: false })
/** 本地时间 HH:mm，秒级 step 使用 HH:mm:ss。步长为正整数秒，min 晚于 max 表示跨午夜。 */
const props = defineProps<{
  modelValue?: string
  min?: string
  max?: string
  step?: string | number
  clearable?: boolean
  disabled?: boolean
  readonly?: boolean
  class?: HTMLAttributes['class']
  style?: HTMLAttributes['style']
}>()
const emit = defineEmits<{ 'update:modelValue': [value: string | undefined], change: [event: Event] }>()
const { locale, t } = useBlueLocale()
const field = useFieldAttrs()
const open = ref(false)
const draft = ref(props.modelValue ?? '')
const locked = computed(() => props.disabled || props.readonly)
watch(() => props.modelValue, value => { draft.value = value ?? '' })
watch(locked, value => { if (value) open.value = false })

function parse(value?: string) {
  if (!value || !/^([01]\d|2[0-3]):[0-5]\d(:[0-5]\d)?$/.test(value)) return
  const [h, m, s = 0] = value.split(':').map(Number)
  return h * 3600 + m * 60 + s
}

const start = computed(() => parse(props.min) ?? 0)
const end = computed(() => parse(props.max) ?? 86399)
const step = computed(() => props.step === 'any' ? 1 : Number.isInteger(Number(props.step)) && Number(props.step) > 0 ? Number(props.step) : 60)
const seconds = computed(() => step.value % 60 !== 0 || [props.min, props.max, props.modelValue].some(v => v?.length === 8))
const units = computed(() => seconds.value ? [3600, 60, 1] : [3600, 60])
const labels = computed(() => [t('小时', 'Hour'), t('分钟', 'Minute'), t('秒', 'Second')])
const pad = (n: number) => String(n).padStart(2, '0')
const part = (value: number, unit: number) => Math.floor(value / unit) % 60

// 每一列只允许选择至少包含一个有效时刻的区间。
function first(from: number, until: number) {
  const min = start.value
  const max = end.value
  if (min <= max || from > max) from = Math.max(from, min)
  const candidate = min + Math.ceil((from - min) / step.value) * step.value
  if (candidate < until && (min <= max ? candidate <= max : candidate <= max || candidate >= min)) return candidate
}
const current = computed(() => parse(draft.value) ?? start.value)
function option(unit: number, n: number) {
  const from = current.value - current.value % unit + (n - part(current.value, unit)) * unit
  const target = from + current.value % unit
  return first(target, target + 1) ?? first(from, from + unit)
}

const valid = computed(() => {
  if (!draft.value) return true
  const value = parse(draft.value)
  return value !== undefined && first(value, value + 1) === value
})
const input = ref<InstanceType<typeof InputGroupInput>>()
watchPostEffect(() => {
  input.value?.$el.setCustomValidity(valid.value ? '' : t('请输入有效且可选的时间', 'Enter a valid, available time'))
})
function edit(value: string) {
  draft.value = value
  if (valid.value) emit('update:modelValue', props.clearable && !value ? undefined : value)
}
async function select(value?: number) {
  if (locked.value) return
  edit(value === undefined ? '' : units.value.map(unit => pad(part(value, unit))).join(':'))
  await nextTick()
  input.value?.$el.dispatchEvent(new Event('change', { bubbles: true }))
}
function scrollSelected(event: Event) {
  const panel = event.target as HTMLElement
  // 只滚动各列，避免 scrollIntoView 连带滚动弹层外的页面。
  for (const list of panel.querySelectorAll<HTMLElement>('[data-slot=toggle-group]')) {
    const item = list.querySelector<HTMLElement>('[data-state=on]:enabled')
      ?? list.querySelector<HTMLElement>('button:enabled')
    if (item) list.scrollTop = item.offsetTop - (list.clientHeight - item.offsetHeight) / 2
  }
}
</script>

<template>
  <Popover v-model:open="open">
    <PopoverAnchor as-child>
      <InputGroup :class="props.class" :style="props.style">
        <InputGroupInput ref="input" :lang="locale" :aria-label="t('请选择时间', 'Choose time')" :size="seconds ? 9 : 6"
          :placeholder="seconds ? 'HH:mm:ss' : 'HH:mm'" v-bind="{ ...field, ...$attrs }"
          type="text" :readonly="readonly" :disabled="disabled" :model-value="draft"
          :maxlength="seconds ? 8 : 5" :aria-invalid="!valid || field['aria-invalid'] || $attrs['aria-invalid']"
          @input="edit(($event.target as HTMLInputElement).value)"
          @change="valid && emit('change', $event)"
          @keydown.alt.down.prevent="!locked && (open = true)" />
        <InputGroupAddon align="inline-end">
          <InputGroupButton v-if="clearable && draft" type="button" size="icon-xs" :disabled="locked"
            :aria-label="t('清空时间', 'Clear time')" @click="select()"><X /></InputGroupButton>
          <PopoverTrigger as-child>
            <InputGroupButton type="button" size="icon-xs" :disabled="locked" :aria-label="t('选择时间', 'Select time')"><Clock /></InputGroupButton>
          </PopoverTrigger>
        </InputGroupAddon>
      </InputGroup>
    </PopoverAnchor>
    <PopoverContent align="start" class="flex w-fit gap-1 p-2" :aria-label="t('选择时间', 'Select time')" @open-auto-focus="scrollSelected">
      <div v-for="(unit, index) in units" :key="unit">
        <div class="py-1 text-center text-xs text-muted-foreground">{{ labels[index] }}</div>
        <ToggleGroup type="single" orientation="vertical" :aria-label="labels[index]" :spacing="1" size="sm"
          class="relative max-h-46 flex-col overflow-y-auto p-1 tabular-nums"
          :model-value="draft ? pad(part(current, unit)) : ''"
          @update:model-value="value => value && select(option(unit, Number(value)))">
          <ToggleGroupItem v-for="n in unit === 3600 ? 24 : 60" :key="n" :value="pad(n - 1)"
            :disabled="option(unit, n - 1) === undefined" class="w-12">{{ pad(n - 1) }}</ToggleGroupItem>
        </ToggleGroup>
      </div>
    </PopoverContent>
  </Popover>
</template>
