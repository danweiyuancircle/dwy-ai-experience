<script setup lang="ts">
/** 明细汇总单项。异常值可用 danger 强调。 */
defineProps<{ label: string; value: string | number; tone?: 'default' | 'danger' }>()
</script>
<template>
  <div class="flex-1 basis-32 text-center" :class="tone === 'danger' && 'text-destructive'">
    <p class="text-sm text-muted-foreground">{{ label }}</p>
    <p class="text-xl font-semibold tabular-nums">{{ value }}</p>
  </div>
</template>
