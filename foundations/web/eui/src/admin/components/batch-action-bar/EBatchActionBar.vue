<script setup lang="ts">
import type { EBatchActionBarProps } from './types'
import { EButton } from '../../../index'
defineProps<EBatchActionBarProps>()
defineEmits<{ 'update:modelValue': [keys: (string | number)[]] }>()
</script>
<template>
  <div v-if="modelValue.length" class="flex flex-wrap items-center gap-2 rounded-md bg-muted px-3 py-2 text-sm">
    <span role="status">已选择 {{ modelValue.length }} 项</span>
    <slot :keys="modelValue" />
    <EButton type="button" class="ml-auto" variant="ghost" size="sm" @click="$emit('update:modelValue', [])">取消选择</EButton>
  </div>
</template>
