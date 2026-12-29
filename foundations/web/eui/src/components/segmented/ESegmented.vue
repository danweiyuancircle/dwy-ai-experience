<script setup lang="ts">
import { ToggleGroup, ToggleGroupItem } from '../../ui/toggle-group'
import type { ESegmentedProps } from './types'

defineOptions({ inheritAttrs: false })
defineProps<ESegmentedProps>()
defineEmits<{ 'update:modelValue': [value: string] }>()
</script>

<template>
  <span v-if="label" class="text-sm text-muted-foreground">{{ label }}</span>
  <ToggleGroup
    :aria-label="label"
    v-bind="$attrs"
    type="single"
    orientation="horizontal"
    :model-value="modelValue"
    @update:model-value="value => { if (typeof value === 'string' && value !== '' && value !== modelValue) $emit('update:modelValue', value) }"
  >
    <ToggleGroupItem v-for="option in options" :key="option.value" :value="option.value">
      {{ option.label }}{{ option.count === undefined ? '' : ' ' + option.count }}
    </ToggleGroupItem>
  </ToggleGroup>
</template>
