<script setup lang="ts">
import type { EColumnSettingsProps } from './types'
import { computed } from 'vue'
import { EButton, ECheckbox, EPopover, type TableColumn } from '../../../index'
import { ArrowUp, ArrowDown, Columns3, Pin } from 'lucide-vue-next'
const props = defineProps<EColumnSettingsProps>()
const emit = defineEmits<{ 'update:modelValue': [columns: TableColumn[]] }>()
const visible = computed(() => props.modelValue ?? props.columns)
const hidden = computed(() => props.columns.filter(c => !visible.value.some(v => v.key === c.key)))

function position(column: TableColumn) {
  if (column.fixed === 'left') return -1
  return column.fixed === 'right' ? 1 : 0
}
function restore(column: TableColumn) {
  emit('update:modelValue', [...visible.value, column].sort((a, b) => position(a) - position(b)))
}
function move(index: number, offset: number) {
  const next = visible.value.slice()
  const [column] = next.splice(index, 1)
  next.splice(index + offset, 0, column)
  emit('update:modelValue', next)
}
function pin(column: TableColumn) {
  const next = visible.value.filter(c => c.key !== column.key)
  const leftCount = next.filter(c => c.fixed === 'left').length
  next.splice(leftCount, 0, { ...column, fixed: column.fixed ? undefined : 'left' })
  emit('update:modelValue', next)
}
</script>
<template>
  <EPopover>
    <template #trigger><EButton variant="outline"><Columns3 />列设置</EButton></template>
    <div v-for="(column, i) in visible" :key="column.key" class="flex items-center gap-1">
      <ECheckbox class="mr-auto" :model-value="true" :disabled="visible.length === 1" :label="column.title"
        @update:model-value="emit('update:modelValue', visible.filter(c => c.key !== column.key))" />
      <EButton variant="ghost" size="icon" :aria-label="'上移' + column.title" :disabled="visible[i - 1]?.fixed !== column.fixed || !i" @click="move(i, -1)"><ArrowUp /></EButton>
      <EButton variant="ghost" size="icon" :aria-label="'下移' + column.title" :disabled="visible[i + 1]?.fixed !== column.fixed || i === visible.length - 1" @click="move(i, 1)"><ArrowDown /></EButton>
      <EButton variant="ghost" size="icon" :aria-label="'固定' + column.title" :aria-pressed="!!column.fixed" @click="pin(column)"><Pin /></EButton>
    </div>
    <ECheckbox v-for="column in hidden" :key="column.key" class="my-2 flex" :label="column.title" :model-value="false"
      @update:model-value="restore(column)" />
    <EButton variant="outline" size="sm" @click="emit('update:modelValue', columns.slice())">恢复默认</EButton>
  </EPopover>
</template>
