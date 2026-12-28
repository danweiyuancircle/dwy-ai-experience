<script setup lang="ts">
/** 放在 ERecordBoard 的 summary 插槽内，按面板宽度排列。 */
defineProps<{
  /** 指标名称。 */
  label: string
  /** 数字按本地格式分组，带单位的字符串原样展示。 */
  value: string | number
  /** 需要提醒的数值使用 danger。 */
  tone?: 'default' | 'danger'
}>()
</script>
<template>
  <div class="record-board-metric flex w-1/2 min-w-0 flex-wrap items-center gap-x-1.5 pr-2 [overflow-wrap:anywhere] @min-[40rem]:w-auto @min-[40rem]:gap-x-3 @min-[40rem]:border-r @min-[40rem]:px-6 first:pl-0 last:border-0"
    :class="tone === 'danger' && 'text-destructive'">
    <span class="text-sm text-muted-foreground">{{ label }}</span>
    <strong class="text-base font-semibold tabular-nums @min-[40rem]:text-lg">{{ typeof value === 'number' ? value.toLocaleString() : value }}</strong>
  </div>
</template>
