<script setup lang="ts">
import { ref } from 'vue'
import { useIntervalFn } from '@vueuse/core'
import { Paperclip } from 'lucide-vue-next'
import { EButton, EPanel } from '../src/core'
import { EAIAttachment, EAIConversation, EAIMessage, EAIPromptInput } from '../src/ai'

const file = '本周迭代记录.md'
const attached = ref(true)
const draft = ref('')
const reply = '深色主题适配已完成。发布前还需安排移动端验收，并补齐发布说明。'
const turns = ref([{ question: '总结本周进展，列出还需跟进的事项。', attached: true, answer: reply }])
const { isActive, pause, resume } = useIntervalFn(() => {
  const turn = turns.value[turns.value.length - 1]!
  turn.answer = reply.slice(0, turn.answer.length + 1)
  if (turn.answer === reply) pause()
}, 100, { immediate: false })

function submit(question: string) {
  turns.value.push({ question, attached: attached.value, answer: '' })
  draft.value = ''
  attached.value = false
  resume()
}
</script>

<template>
  <EPanel title="迭代小助手" description="使用固定示例回复，可随时停止生成。">
    <div class="mx-auto flex max-w-3xl flex-col gap-4">
      <EAIConversation class="h-[45vh]">
        <template v-for="(turn, index) in turns" :key="index">
          <EAIMessage role="user">
            <p v-if="turn.attached" class="flex items-center gap-1 text-xs"><Paperclip class="size-3" aria-hidden="true" />{{ file }}</p>
            {{ turn.question }}
          </EAIMessage>
          <EAIMessage role="assistant">
            {{ turn.answer }}
            <template #actions>
              <span v-if="turn.answer !== reply" class="text-xs text-muted-foreground">
                {{ isActive && index === turns.length - 1 ? '正在生成…' : '已停止' }}
              </span>
            </template>
          </EAIMessage>
        </template>
      </EAIConversation>
      <EAIPromptInput v-model="draft" :streaming="isActive" @submit="submit" @stop="pause">
        <template v-if="attached" #attachments>
          <EAIAttachment :name="file" @remove="attached = false" />
        </template>
        <template #tools>
          <EButton type="button" size="sm" variant="ghost" :disabled="attached" @click="attached = true">
            <Paperclip aria-hidden="true" />添加示例附件
          </EButton>
        </template>
      </EAIPromptInput>
    </div>
  </EPanel>
</template>
