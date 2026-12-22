<script setup lang="ts">
import EStatCard from './EStatCard.vue'
/** 快捷入口整卡跳转，target 和 rel 透传到链接。 */
defineProps<{ title: string; description: string; to: string }>()
</script>
<template>
  <EStatCard :title="title" :value="description" :to="to">
    <p class="font-semibold">{{ title }}</p>
    <p class="text-sm text-muted-foreground">{{ description }}</p>
    <template v-if="$slots.icon" #icon><slot name="icon" /></template>
  </EStatCard>
</template>
