<script setup lang="ts">
import { Terminal } from 'lucide-vue-next'
import EAICodeBlock from '../EAICodeBlock.vue'
import TraceDetails from './TraceDetails.vue'

/** 只展示命令和累计输出，未提供退出码时视为运行中。 */
defineProps<{ command: string, output: string, exitCode?: number }>()
</script>

<template>
  <TraceDetails
    :title="exitCode === undefined ? `运行中 · ${command}` : `${command} · 退出码 ${exitCode}`"
    :status="exitCode === undefined ? 'running' : exitCode === 0 ? undefined : 'error'"
  >
    <template #icon><Terminal /></template>
    <EAICodeBlock :code="output" wrap />
  </TraceDetails>
</template>
