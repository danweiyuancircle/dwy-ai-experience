<script setup lang="ts">
import { ref } from 'vue'
import { EButton, ESelect } from '../../src/core'
import { EAIAttachment, EAICodeBlock, EAIConversation, EAIMessage, EAIPromptInput } from '../../src/ai'

/** 页面切换时由目录重新挂载，各示例不共享状态。 */
defineProps<{ name: string }>()
const count = ref(8)
const role = ref<'user' | 'assistant'>('assistant')
const draft = ref('总结本周迭代记录')
const submitted = ref('')
const streaming = ref(false)
const attached = ref(true)
const state = ref<'uploading' | 'processing' | 'error' | 'done'>('done')
const states = [
  { value: 'uploading', label: '上传中' }, { value: 'processing', label: '处理中' },
  { value: 'error', label: '失败' }, { value: 'done', label: '完成' },
]
const wrap = ref(false)
const numbers = ref(true)
const code = "import { ref } from 'vue'\nimport { EAIConversation, EAIMessage, EAIPromptInput, EAIAttachment, EAICodeBlock } from '@dwydev/eui/ai'\n\nconst draft = ref('')"

function submit(text: string) {
  submitted.value = text
  draft.value = ''
  streaming.value = true
}
</script>

<template>
  <div class="flex min-w-0 flex-col gap-4">
    <template v-if="name === 'EAIConversation'">
      <EAIConversation class="h-72">
        <EAIMessage v-for="n in count" :key="n" :role="n % 2 ? 'user' : 'assistant'">
          {{ n % 2 ? '第 ' + (n + 1) / 2 + ' 轮 · 当前进度如何？' : '已完成第 ' + n / 2 + ' 轮检查。' }}
        </EAIMessage>
      </EAIConversation>
      <EButton class="self-start" variant="outline" @click="count += 2">追加一轮消息</EButton>
    </template>
    <EAIMessage v-else-if="name === 'EAIMessage'" :role="role">
      {{ role === 'user' ? '本周完成了什么？' : '完成了浅色与深色主题适配。' }}
      <template #actions>
        <EButton variant="ghost" size="sm" @click="role = role === 'user' ? 'assistant' : 'user'">
          切换为{{ role === 'user' ? '助手' : '用户' }}
        </EButton>
      </template>
    </EAIMessage>
    <template v-else-if="name === 'EAIPromptInput'">
      <EAIPromptInput v-model="draft" :streaming="streaming" @submit="submit" @stop="streaming = false" />
      <p aria-live="polite" class="text-sm text-muted-foreground wrap-anywhere">
        {{ submitted ? (streaming ? '模拟生成中，可点击停止' : '已停止') + ' · ' + submitted : 'Enter 发送，Shift + Enter 换行。仅本地演示。' }}
      </p>
    </template>
    <div v-else-if="name === 'EAIAttachment'" class="flex flex-wrap items-center gap-3">
      <EAIAttachment v-if="attached" name="迭代记录.md" :state="state" @remove="attached = false">
        <span class="text-xs text-muted-foreground">{{ states.find(item => item.value === state)?.label }}</span>
      </EAIAttachment>
      <EButton v-else variant="outline" @click="attached = true">恢复附件</EButton>
      <ESelect v-model="state" aria-label="附件状态" :options="states" />
    </div>
    <template v-else-if="name === 'EAICodeBlock'">
      <EAICodeBlock title="TypeScript" :code="code" :line-numbers="numbers" :wrap="wrap" />
      <div class="flex gap-2">
        <EButton variant="outline" size="sm" :aria-pressed="numbers" @click="numbers = !numbers">{{ numbers ? '隐藏' : '显示' }}行号</EButton>
        <EButton variant="outline" size="sm" :aria-pressed="wrap" @click="wrap = !wrap">{{ wrap ? '取消换行' : '自动换行' }}</EButton>
      </div>
    </template>
  </div>
</template>
