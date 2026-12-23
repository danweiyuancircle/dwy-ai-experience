<script setup lang="ts">
import { FileText, X } from 'lucide-vue-next'
import { Attachment, AttachmentAction, AttachmentActions, AttachmentContent, AttachmentMedia, AttachmentTitle } from '../ui/attachment'

/** 仅展示附件。宿主传入移除监听器时显示移除按钮。 */
defineProps<{
  name: string
  state?: 'idle' | 'uploading' | 'processing' | 'error' | 'done'
  onRemove?: () => void
}>()
defineEmits<{ remove: [] }>()
</script>

<template>
  <Attachment :state="state">
    <AttachmentMedia><slot name="media"><FileText /></slot></AttachmentMedia>
    <AttachmentContent>
      <AttachmentTitle>{{ name }}</AttachmentTitle>
      <slot />
    </AttachmentContent>
    <AttachmentActions v-if="onRemove">
      <AttachmentAction type="button" :aria-label="`移除 ${name}`" @click="$emit('remove')"><X /></AttachmentAction>
    </AttachmentActions>
  </Attachment>
</template>
