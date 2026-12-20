<script setup lang="ts">
import { ToggleGroup as EToggleGroup, ToggleGroupItem as EToggleGroupItem } from '../ui/toggle-group'
defineOptions({ components: { EToggleGroup, EToggleGroupItem } })
import type { SegmentedOption } from '../../admin/components/segmented-filter/types'
/** 单选条件。点击当前项不取消，外部可用空串清空选中状态。 */
defineProps<{ modelValue: string; options: SegmentedOption[]; label?: string }>()
defineEmits<{ 'update:modelValue': [value: string] }>()
</script>
<template>
  <div class="contents">
    <span v-if="label" class="text-sm text-muted-foreground">{{ label }}</span>
    <EToggleGroup type="single" :aria-label="label" :model-value="modelValue" variant="outline" class="flex-wrap bg-background"
      @update:model-value="value => { if (typeof value === 'string' && value) $emit('update:modelValue', value) }">
      <EToggleGroupItem v-for="option in options" :key="option.value" :value="option.value" class="data-[state=on]:bg-primary data-[state=on]:text-primary-foreground">
        {{ option.label }}{{ option.count === undefined ? '' : ' ' + option.count }}
      </EToggleGroupItem>
    </EToggleGroup>
  </div>
</template>
