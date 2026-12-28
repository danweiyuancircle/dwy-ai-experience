<script setup lang="ts">
/** 明细列表容器。filters 和 actions 共用工具栏，notice、summary 和默认明细按需显示。 */
defineProps<{
  /** 仅在提供 summary 插槽时展示。 */
  summaryTitle?: string
}>()
</script>
<template>
  <div class="record-board @container flex h-full min-h-0 w-full min-w-0 flex-col gap-3">
    <div v-if="$slots.notice" class="record-board-notice"><slot name="notice" /></div>
    <div v-if="$slots.filters || $slots.actions" class="record-board-toolbar flex shrink-0 flex-wrap items-center gap-2">
      <div v-if="$slots.filters" class="record-board-filters flex min-w-0 flex-1 basis-36 flex-wrap items-center gap-3">
        <slot name="filters" />
      </div>
      <div v-if="$slots.actions" class="record-board-actions ml-auto flex flex-wrap items-center gap-2">
        <slot name="actions" />
      </div>
    </div>
    <div v-if="$slots.summary" class="record-board-summary space-y-2">
      <h2 v-if="summaryTitle" class="text-sm font-medium">{{ summaryTitle }}</h2>
      <div class="record-board-metrics flex-wrap gap-y-2 has-[>.record-board-metric]:flex"><slot name="summary" /></div>
    </div>
    <div v-if="$slots.default" class="record-board-body flex min-h-0 min-w-0 flex-1 flex-col"><slot /></div>
  </div>
</template>
