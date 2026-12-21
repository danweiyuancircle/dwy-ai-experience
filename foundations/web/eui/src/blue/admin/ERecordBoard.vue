<script setup lang="ts">
/** 明细列表容器。说明、筛选、汇总由同名插槽按需提供。 */
defineProps<{ summaryTitle?: string }>()
</script>
<template>
  <div class="flex min-h-0 min-w-0 flex-col gap-4">
    <div v-if="$slots.notice" class="record-board-notice"><slot name="notice" /></div>
    <div v-if="$slots.filters" class="record-board-filters flex flex-wrap items-center gap-3 rounded-lg bg-muted p-3"><slot name="filters" /></div>
    <div v-if="$slots.summary" class="record-board-summary space-y-2">
      <h2 v-if="summaryTitle" class="text-sm font-medium">{{ summaryTitle }}</h2>
      <div class="record-board-metrics flex flex-wrap justify-center gap-4 rounded-xl border bg-card p-4"><slot name="summary" /></div>
    </div>
    <div class="record-board-body flex min-h-0 min-w-0 flex-1 flex-col"><slot /></div>
  </div>
</template>
