<script setup lang="ts">
import type { OverviewSection } from './overview'
/** 按容器宽度切换列数，columns 是最大列数。 */
defineProps<{ columns?: OverviewSection['columns'] }>()
</script>
<template>
  <div class="@container">
    <div data-card-grid class="grid grid-cols-1 gap-4 @min-[36rem]:grid-cols-2"
      :class="[columns === 4 ? '@min-[56rem]:grid-cols-4' : columns !== 2 && '@min-[56rem]:grid-cols-3', columns === 5 && '@min-[72rem]:grid-cols-5']">
      <slot />
    </div>
  </div>
</template>
