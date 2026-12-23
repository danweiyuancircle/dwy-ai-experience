<script setup lang="ts">
import { computed } from 'vue'
import StepGroup from './StepGroup.vue'
import type { EAIProgressStep } from '.'

/** 计划默认展开，进度按已完成步骤占比计算。 */
const props = defineProps<{ title: string, steps: readonly EAIProgressStep[] }>()
const done = computed(() => props.steps.filter(step => step.status === 'done').length)
</script>

<template>
  <StepGroup :title="title" :steps="steps" default-open>
    <template #count>{{ done }}/{{ steps.length }}</template>
  </StepGroup>
</template>
