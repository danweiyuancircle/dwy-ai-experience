<script setup lang="ts">
import { computed } from 'vue'
import { Trace } from '../../ui/trace'
import StepGroup from './StepGroup.vue'
import type { EAIProgressStep } from '.'

/** 按状态分组，保留组内顺序，已完成组默认折叠。 */
const props = defineProps<{ steps: readonly EAIProgressStep[] }>()
const remaining = computed(() => props.steps.filter(step => step.status !== 'done'))
const completed = computed(() => props.steps.filter(step => step.status === 'done'))
</script>

<template>
  <Trace>
    <StepGroup v-if="remaining.length" title="待处理" :steps="remaining" default-open>
      <template #count>{{ remaining.length }}</template>
    </StepGroup>
    <StepGroup v-if="completed.length" title="已完成" :steps="completed" status="done">
      <template #count>{{ completed.length }}</template>
    </StepGroup>
  </Trace>
</template>
