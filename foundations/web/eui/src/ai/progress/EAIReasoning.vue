<script setup lang="ts">
import { TraceCollapsible, TraceCollapsibleContent, TraceCollapsibleTrigger, TraceLine, TraceTitle } from '../../ui/trace'

/** 默认插槽仅放置允许公开的推理摘要。流式期间自动展开，用户操作后保留其选择。 */
defineProps<{ streaming?: boolean, title?: string }>()
const open = defineModel<boolean | undefined>('open', { default: undefined })
</script>

<template>
  <TraceCollapsible :open="open ?? streaming" @update:open="open = $event">
    <TraceCollapsibleTrigger>
      <TraceLine :status="streaming ? 'running' : undefined">
        <TraceTitle>{{ title ?? (streaming ? '正在分析…' : '分析摘要') }}</TraceTitle>
      </TraceLine>
    </TraceCollapsibleTrigger>
    <TraceCollapsibleContent class="whitespace-pre-wrap"><slot /></TraceCollapsibleContent>
  </TraceCollapsible>
</template>
