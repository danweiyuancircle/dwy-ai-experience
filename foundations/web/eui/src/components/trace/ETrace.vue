<script setup lang="ts">
import type { ETraceProps } from './types'
import { Circle, LoaderCircle, CircleCheck, CircleAlert, CircleX } from 'lucide-vue-next'
defineProps<ETraceProps>()
const icons = { pending: Circle, running: LoaderCircle, success: CircleCheck, warning: CircleAlert, error: CircleX }
const labels = { pending: '等待', running: '进行中', success: '完成', warning: '警告', error: '失败' }
</script>
<template>
  <ol class="space-y-3 text-sm">
    <li v-for="item in items" :key="item.id" class="flex items-start gap-2">
      <component :is="icons[item.status]" class="mt-0.5 size-4 shrink-0" :class="{
        'text-destructive': item.status === 'error', 'text-success-foreground': item.status === 'success',
        'text-warning': item.status === 'warning', 'motion-safe:animate-spin': item.status === 'running'
      }" />
      <span class="sr-only">{{ labels[item.status] }}</span>
      <details v-if="item.detail" class="min-w-0 flex-1" :open="['error','warning'].includes(item.status)">
        <summary class="cursor-pointer">{{ item.title }} <span class="float-right text-muted-foreground">{{ item.duration }}</span></summary>
        <div class="mt-2 whitespace-pre-wrap break-words"><slot name="detail" :item="item">{{ item.detail }}</slot></div>
      </details>
      <template v-else>{{ item.title }}<span class="ml-auto text-muted-foreground">{{ item.duration }}</span></template>
    </li>
  </ol>
</template>
