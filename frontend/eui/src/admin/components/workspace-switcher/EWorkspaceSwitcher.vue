<script setup lang="ts">
import type { EWorkspaceSwitcherProps } from './types'
import { ESelect } from '../../../index'
import { Building2 } from 'lucide-vue-next'
defineProps<EWorkspaceSwitcherProps>()
defineEmits<{ 'update:modelValue': [value: string] }>()
</script>
<template>
  <div class="flex items-center gap-2">
    <Building2 class="size-4" />
    <ESelect aria-label="工作空间" :options="options" :model-value="modelValue"
      @update:model-value="typeof $event === 'string' && $emit('update:modelValue', $event)" />
  </div>
</template>
