<script setup lang="ts">
import { Circle, CircleCheck, CircleDashed, CircleX } from 'lucide-vue-next'
import { TraceDescription, TraceIcon, TraceLine, TraceTitle } from '../../ui/trace'
import type { EAIProgressStep } from '.'

defineProps<Pick<EAIProgressStep, 'title' | 'status'>>()
const icons = { done: CircleCheck, pending: Circle, running: CircleDashed, error: CircleX }
const labels = { done: '已完成', pending: '待处理', running: '进行中', error: '失败' }
</script>

<template>
  <TraceLine :status="status === 'done' ? undefined : status">
    <TraceIcon><component :is="icons[status]" aria-hidden="true" /></TraceIcon>
    <span class="sr-only">{{ labels[status] }}</span>
    <TraceTitle>{{ title }}</TraceTitle>
    <TraceDescription v-if="$slots.default"><slot /></TraceDescription>
  </TraceLine>
</template>
