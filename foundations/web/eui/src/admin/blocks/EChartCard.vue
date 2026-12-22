<script setup lang="ts">
import { EPanel } from '../../core/index'
/** 统计图表卡，extra 插槽放日期等次级操作。 */
defineProps<{ title: string; description?: string }>()
</script>
<template>
  <EPanel class="min-w-0" :title="title" :description="description">
    <template v-if="$slots.extra" #action><slot name="extra" /></template>
    <slot />
  </EPanel>
</template>
