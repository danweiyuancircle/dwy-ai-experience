<script setup lang="ts">
import { ref } from 'vue'
import { ArrowDown, ArrowUp, Check, RotateCcw } from 'lucide-vue-next'
import { EBadge, EButton, EEmpty } from '../../src/core'
import { EMotionList } from '../../src/motion'

const tasks = [
  { id: 'events', title: '同步访问日志' },
  { id: 'daily', title: '生成用量日报' },
  { id: 'review', title: '复核异常请求' },
  { id: 'archive', title: '归档本周报表' },
]
const queue = ref([...tasks])

function move(index: number, offset: number) {
  const [task] = queue.value.splice(index, 1)
  queue.value.splice(index + offset, 0, task)
}
</script>

<template>
  <div class="min-w-0 space-y-3">
    <div class="flex flex-wrap items-center justify-between gap-2">
      <EBadge variant="secondary" role="status">待处理 {{ queue.length }} 项</EBadge>
      <EButton size="sm" variant="outline" @click="queue = [...tasks]"><RotateCcw aria-hidden="true" />还原队列</EButton>
    </div>
    <EMotionList v-slot="{ item, index }" :items="queue" item-key="id" class="divide-y" aria-label="待处理任务">
      <div class="flex flex-wrap items-center gap-2 py-2">
        <EBadge variant="outline" class="tabular-nums">{{ index + 1 }}</EBadge>
        <span class="text-sm font-medium">{{ item.title }}</span>
        <div class="ml-auto flex items-center gap-1">
          <EButton variant="ghost" size="icon-sm" :disabled="index === 0" :aria-label="'上移' + item.title"
            @click="move(index, -1)"><ArrowUp aria-hidden="true" /></EButton>
          <EButton variant="ghost" size="icon-sm" :disabled="index === queue.length - 1" :aria-label="'下移' + item.title"
            @click="move(index, 1)"><ArrowDown aria-hidden="true" /></EButton>
          <EButton size="sm" variant="link" :aria-label="'完成' + item.title"
            @click="queue = queue.filter(task => task.id !== item.id)"><Check aria-hidden="true" />完成</EButton>
        </div>
      </div>
    </EMotionList>
    <EEmpty v-if="!queue.length" title="全部任务已完成" />
  </div>
</template>
