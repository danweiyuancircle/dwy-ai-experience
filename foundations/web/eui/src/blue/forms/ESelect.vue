<script setup lang="ts">
import { computed } from 'vue'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '../ui/select'
import { useFieldAttrs } from './fields'

defineOptions({ inheritAttrs: false })
/** 单选下拉框。选中后返回原始 option.value，包括空字符串和数字。 */
const props = defineProps<{
  modelValue?: string | number
  options: readonly { label: string; value: string | number; disabled?: boolean }[]
  disabled?: boolean
  placeholder?: string
  size?: 'sm' | 'default'
}>()
const emit = defineEmits<{ 'update:modelValue': [value: string | number] }>()
const field = useFieldAttrs()
const selected = computed(() => props.options.find(item => item.value === props.modelValue))
// Reka 保留空字符串用于取消选择，控件内部使用带类型的非空值。
const key = (value: string | number) => typeof value + ':' + value
function select(value: unknown) {
  const item = props.options.find(item => key(item.value) === value)
  if (item) emit('update:modelValue', item.value)
}
</script>

<template>
  <Select :model-value="selected ? key(selected.value) : ''" :disabled="disabled" @update:model-value="select">
    <SelectTrigger v-bind="{ ...field, ...$attrs }" :size="size">
      <SelectValue :placeholder="placeholder">{{ selected?.label }}</SelectValue>
    </SelectTrigger>
    <SelectContent>
      <SelectItem v-for="item in options" :key="key(item.value)" :value="key(item.value)" :disabled="item.disabled">{{ item.label }}</SelectItem>
    </SelectContent>
  </Select>
</template>
