<script setup lang="ts">
import { CircleAlert } from 'lucide-vue-next'
import EAICodeBlock from '../EAICodeBlock.vue'
import TraceDetails from './TraceDetails.vue'

/** 宿主按调用顺序传入已脱敏的栈帧，保留各运行时原始格式。 */
defineProps<{ error: string, frames: readonly string[] }>()
</script>

<template>
  <TraceDetails :title="error" status="error">
    <template #icon><CircleAlert /></template>
    <EAICodeBlock :code="frames.join('\n')" wrap />
  </TraceDetails>
</template>
