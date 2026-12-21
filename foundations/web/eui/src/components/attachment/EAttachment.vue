<script setup lang="ts">
import type { EAttachmentProps } from './types'
import { FileText, Eye, Download, X } from 'lucide-vue-next'
import { EButton } from '../button'
import { EProgress } from '../progress'
defineProps<EAttachmentProps>()
type Attachment = EAttachmentProps['files'][number]
defineEmits<{ preview: [file: Attachment], download: [file: Attachment], remove: [file: Attachment] }>()
</script>
<template>
  <ul class="divide-y text-sm">
    <li v-for="file in files" :key="file.uid" class="flex items-center gap-2 py-2">
      <FileText class="size-5 shrink-0" />
      <div class="min-w-0 flex-1">
        <div class="break-all font-medium">{{ file.name }}</div>
        <span class="text-xs text-muted-foreground">{{ file.sizeLabel }}</span>
        <EProgress v-if="file.status === 'uploading'" :model-value="file.percentage" :aria-label="file.name" />
        <span v-if="file.status === 'error'" class="text-destructive">上传失败</span>
      </div>
      <EButton type="button" v-if="previewable" size="icon" variant="ghost" :aria-label="'预览 ' + file.name" @click="$emit('preview', file)"><Eye /></EButton>
      <EButton type="button" v-if="downloadable && file.status === 'success'" size="icon" variant="ghost" :aria-label="'下载 ' + file.name" @click="$emit('download', file)"><Download /></EButton>
      <EButton type="button" v-if="removable" size="icon" variant="ghost" :aria-label="'移除 ' + file.name" @click="$emit('remove', file)"><X /></EButton>
    </li>
  </ul>
</template>
