<script setup lang="ts">
import StepGroup from './StepGroup.vue'
import type { EAIProgressStep } from '.'

/** steps 为子代理的工具调用，默认插槽放置输出结果。 */
defineProps<{ title: string, status: EAIProgressStep['status'], steps: readonly EAIProgressStep[] }>()
</script>

<template>
  <StepGroup :title="title" :status="status" :steps="steps" :default-open="status === 'running'">
    <div v-if="$slots.default" class="mt-3 text-sm"><slot /></div>
  </StepGroup>
</template>
