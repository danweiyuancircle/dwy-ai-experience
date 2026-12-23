<script setup lang="ts">
import { computed, ref } from 'vue'
import { useIntervalFn } from '@vueuse/core'
import { EButton } from '../../src/core'
import {
  EAIChainOfThought, EAIPlan, EAIQueue, EAIReasoning, EAISubagent, EAITask,
  type EAIProgressStep,
} from '../../src/ai/progress'

/** 每次进入示例使用本地演示数据。 */
defineProps<{ name: string }>()
const records = [
  { title: '读取迭代记录', detail: '读取「本周迭代记录.md」，共 3 条更新。' },
  { title: '核对验收状态', detail: '深色模式已完成，移动端验收需要测试设备。' },
  { title: '整理发布清单', detail: '列出设备安排及发布说明两项待办。' },
]
const current = ref(1)
const steps = computed<EAIProgressStep[]>(() => records.map((item, index) => ({
  ...item,
  status: index < current.value ? 'done' : index === current.value ? 'running' : 'pending',
  detail: index < current.value ? item.detail : undefined,
})))
const complete = computed(() => current.value === records.length)
const completed = records.map(item => ({ ...item, status: 'done' as const }))
const summary = '从迭代记录中提取未完成的事项，按验收和发布两个环节整理。'
const length = ref(summary.length)
const { isActive, pause, resume } = useIntervalFn(() => {
  if (++length.value === summary.length) pause()
}, 100, { immediate: false })
</script>

<template>
  <div class="flex flex-col items-start gap-4">
    <EAIChainOfThought v-if="name === 'EAIChainOfThought'" title="已整理迭代记录" :steps="completed" />
    <EAISubagent v-else-if="name === 'EAISubagent'" title="发布检查助手" status="done" :steps="completed">
      已生成清单，发布前还需完成移动端验收并补齐发布说明。
    </EAISubagent>
    <template v-else-if="name === 'EAIReasoning'">
      <EAIReasoning :streaming="isActive">{{ summary.slice(0, length) }}</EAIReasoning>
      <EButton size="sm" variant="outline" :disabled="isActive" @click="length = 0; resume()">重新演示</EButton>
    </template>
    <template v-else>
      <EAIPlan v-if="name === 'EAIPlan'" title="准备发布" :steps="steps" />
      <EAIQueue v-else-if="name === 'EAIQueue'" :steps="steps" />
      <EAITask v-else-if="name === 'EAITask'" title="生成发布清单" :status="complete ? 'done' : 'running'" :steps="steps" />
      <EButton size="sm" variant="outline" @click="current = complete ? 0 : current + 1">
        {{ complete ? '重新演示' : '完成当前步骤' }}
      </EButton>
    </template>
  </div>
</template>
