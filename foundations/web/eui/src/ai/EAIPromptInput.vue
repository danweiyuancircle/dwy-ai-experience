<script setup lang="ts">
import { ArrowUp, Square } from 'lucide-vue-next'
import { computed } from 'vue'
import { InputGroup, InputGroupAddon, InputGroupButton, InputGroupTextarea } from '../ui/input-group'

/** 宿主控制生成状态，收到 submit 后自行决定是否清空草稿。 */
const props = withDefaults(defineProps<{
  streaming?: boolean
  disabled?: boolean
  placeholder?: string
}>(), { placeholder: '输入消息…' })
const text = defineModel<string>({ required: true })
const emit = defineEmits<{ submit: [text: string], stop: [] }>()
const canSubmit = computed(() => !props.disabled && !props.streaming && !!text.value.trim())

function onEnter(event: KeyboardEvent) {
  // Safari 结束候选词选择时可能已重置 isComposing。
  if (event.isComposing || event.keyCode === 229 || event.shiftKey) return
  event.preventDefault()
  if (canSubmit.value && !event.repeat) emit('submit', text.value)
}
</script>

<template>
  <InputGroup>
    <InputGroupAddon v-if="$slots.attachments" align="block-start" class="flex-wrap">
      <slot name="attachments" />
    </InputGroupAddon>
    <InputGroupTextarea v-model="text" :disabled="disabled" :placeholder="placeholder"
      aria-label="消息内容" @keydown.enter="onEnter" />
    <InputGroupAddon align="block-end">
      <slot name="tools" />
      <InputGroupButton type="button" class="ml-auto" variant="default" size="icon-sm"
        :aria-label="streaming ? '停止生成' : '发送消息'" :disabled="streaming ? disabled : !canSubmit"
        @click="streaming ? emit('stop') : emit('submit', text)">
        <Square v-if="streaming" />
        <ArrowUp v-else />
      </InputGroupButton>
    </InputGroupAddon>
  </InputGroup>
</template>
