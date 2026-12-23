<script setup lang="ts">
import StepGroup from './StepGroup.vue'
import type { EAIProgressStep } from '.'

/** 展示任务执行过程，进行中的任务初始展开。 */
defineProps<{ title: string, status: EAIProgressStep['status'], steps: readonly EAIProgressStep[] }>()
</script>

<template>
  <StepGroup :title="title" :status="status" :steps="steps" :default-open="status === 'running'" />
</template>
