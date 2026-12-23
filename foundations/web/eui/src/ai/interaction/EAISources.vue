<script setup lang="ts">
import { ArrowUpRight, Globe } from 'lucide-vue-next'
import {
  Trace, TraceCollapsible, TraceCollapsibleContent, TraceCollapsibleTrigger,
  TraceIcon, TraceLine, TraceTitle,
} from '../../ui/trace'
import { sourceUrl, type Source } from './source'

/** 按原文顺序展示引用，非法链接仅显示标题。 */
defineProps<{ sources: readonly Source[] }>()
const open = defineModel<boolean>('open', { default: true })
</script>

<template>
  <Trace v-if="sources.length">
    <TraceCollapsible v-model:open="open">
      <TraceCollapsibleTrigger>
        <TraceLine>
          <TraceIcon><Globe /></TraceIcon>
          <TraceTitle>引用了 {{ sources.length }} 个来源</TraceTitle>
        </TraceLine>
      </TraceCollapsibleTrigger>
      <TraceCollapsibleContent>
        <Trace>
          <a v-for="(item, index) in sources" :key="index"
            :href="sourceUrl(item.url)?.href" target="_blank" rel="noopener noreferrer">
            <TraceLine>
              <TraceTitle>{{ item.title }}</TraceTitle>
              <TraceIcon v-if="sourceUrl(item.url)"><ArrowUpRight /></TraceIcon>
            </TraceLine>
          </a>
        </Trace>
      </TraceCollapsibleContent>
    </TraceCollapsible>
  </Trace>
</template>
