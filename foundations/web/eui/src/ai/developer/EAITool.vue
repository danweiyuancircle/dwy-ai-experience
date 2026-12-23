<script setup lang="ts">
import { Wrench } from 'lucide-vue-next'
import { Trace, TraceIcon, TraceLine, TraceTitle } from '../../ui/trace'
import EAICodeBlock from '../EAICodeBlock.vue'
import TraceDetails from './TraceDetails.vue'

/** 工具参数和结果由宿主脱敏后传入，组件不执行调用。 */
defineProps<{
  name: string
  input: string
  output?: string
  status: 'running' | 'done' | 'error' | 'denied'
}>()
const labels = { running: '调用中', done: '已完成', error: '调用失败', denied: '已拒绝' }
</script>

<template>
  <Trace v-if="status === 'denied'">
    <TraceLine><TraceIcon><Wrench /></TraceIcon><TraceTitle>已拒绝 · {{ name }}</TraceTitle></TraceLine>
  </Trace>
  <TraceDetails v-else :title="`${labels[status]} · ${name}`" :status="status === 'done' ? undefined : status">
    <template #icon><Wrench /></template>
    <EAICodeBlock :code="input" title="输入" wrap />
    <EAICodeBlock v-if="output !== undefined" :code="output" :title="status === 'error' ? '错误' : '输出'" wrap />
  </TraceDetails>
</template>
