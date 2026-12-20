<script setup lang="ts">
/** 记录编号使用等宽字体，空值展示占位。 */
withDefaults(defineProps<{ text?: string | number | null; emptyText?: string }>(), { emptyText: '—' })
</script>
<template>
  <span class="font-mono text-xs" :class="(text == null || text === '' || text === emptyText) && 'text-muted-foreground'">{{ text == null || text === '' ? emptyText : text }}</span>
</template>
