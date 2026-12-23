<script setup lang="ts">
import { computed } from 'vue'
import { Trace, TraceCollapsible, TraceCollapsibleContent, TraceCollapsibleTrigger } from '../../ui/trace'
import StepLine from './StepLine.vue'
import type { EAIProgressStep } from '.'

const props = defineProps<{
  title: string
  status?: EAIProgressStep['status']
  steps: readonly EAIProgressStep[]
}>()
const groupStatus = computed(() => props.status
  ?? (['error', 'running', 'pending', 'done'] as const).find(status => props.steps.some(step => step.status === status))
  ?? 'pending')
</script>

<template>
  <TraceCollapsible>
    <TraceCollapsibleTrigger>
      <StepLine :title="title" :status="groupStatus">
        <template v-if="$slots.count"><slot name="count" /></template>
      </StepLine>
    </TraceCollapsibleTrigger>
    <TraceCollapsibleContent>
      <Trace v-if="steps.length">
        <template v-for="(step, index) in steps" :key="index">
          <TraceCollapsible v-if="step.detail">
            <TraceCollapsibleTrigger>
              <StepLine :title="step.title" :status="step.status" />
            </TraceCollapsibleTrigger>
            <TraceCollapsibleContent class="whitespace-pre-wrap">{{ step.detail }}</TraceCollapsibleContent>
          </TraceCollapsible>
          <StepLine v-else :title="step.title" :status="step.status" />
        </template>
      </Trace>
      <slot />
    </TraceCollapsibleContent>
  </TraceCollapsible>
</template>
