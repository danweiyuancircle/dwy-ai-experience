<script setup lang="ts">
import { ref } from 'vue'
import {
  EAIConfirmation, EAIContext, EAIInlineCitation, EAIModelSelector, EAISources, EAISuggestion,
} from '../../src/ai/interaction'
import { EButton } from '../../src/core'

/** 各示例仅更新本地状态，不连接模型或执行工具。 */
defineProps<{ name: string }>()
const sources = [
  { title: 'Vue 组合式 API', url: 'https://cn.vuejs.org/guide/extras/composition-api-faq.html', description: '使用可组合的函数组织和复用有状态逻辑。' },
  { title: 'Vue 响应式基础', url: 'https://cn.vuejs.org/guide/essentials/reactivity-fundamentals.html' },
]
const model = ref('standard')
const effort = ref('medium')
const decision = ref<boolean>()
const question = ref('')
</script>

<template>
  <div class="flex w-full max-w-xl flex-col items-start gap-4 text-sm">
    <EAIModelSelector v-if="name === 'EAIModelSelector'" v-model="model" v-model:effort="effort"
      :models="[{ label: '标准模型', value: 'standard' }, { label: '快速模型', value: 'fast' }]"
      :efforts="[{ label: '低', value: 'low' }, { label: '中', value: 'medium' }, { label: '高', value: 'high' }]" />
    <EAISources v-else-if="name === 'EAISources'" :sources="sources" />
    <p v-else-if="name === 'EAIInlineCitation'">
      Vue 可以通过组合式函数复用有状态逻辑。<EAIInlineCitation :source="sources[0]!" />
    </p>
    <EAIContext v-else-if="name === 'EAIContext'" :used="32000" :limit="128000">
      <div class="flex justify-between"><span>输入</span><span>24,000</span></div>
      <div class="flex justify-between"><span>输出</span><span>8,000</span></div>
    </EAIContext>
    <template v-else-if="name === 'EAIConfirmation'">
      <EAIConfirmation v-if="decision === undefined" title="允许读取迭代记录？" @decide="decision = $event">
        示例工具将使用记录生成摘要。
      </EAIConfirmation>
      <div v-else class="flex items-center gap-3">
        <span role="status">{{ decision ? '已允许' : '已拒绝' }}</span>
        <EButton type="button" variant="outline" size="sm" @click="decision = undefined">重新演示</EButton>
      </div>
    </template>
    <template v-else-if="name === 'EAISuggestion'">
      <div class="flex flex-wrap gap-2">
        <EAISuggestion v-for="prompt in ['总结本周进展', '列出待办事项', '起草发布说明']"
          :key="prompt" :prompt="prompt" @select="question = $event" />
      </div>
      <p v-if="question" role="status">已选择「{{ question }}」</p>
    </template>
  </div>
</template>
