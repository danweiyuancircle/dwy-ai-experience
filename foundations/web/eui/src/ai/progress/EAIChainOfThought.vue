<script setup lang="ts">
import StepGroup from './StepGroup.vue'
import type { EAIProgressStep } from '.'

/** 展示调用方提供的公开操作摘要，展开后按顺序列出步骤。 */
defineProps<{ title: string, steps: readonly EAIProgressStep[] }>()
</script>

<template>
  <StepGroup :title="title" :steps="steps">
    <template #count>{{ steps.length }} 步</template>
  </StepGroup>
</template>
