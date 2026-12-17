<script setup lang="ts">
import { computed, ref } from 'vue'
import { copyText, formatFileSize, saveBlob } from '@dwydev/eui/kit'
import EDemoBlock from '../../components/DemoBlock.vue'

const bytes = ref('1536')
const result = computed(() => /^\d+$/.test(bytes.value) && Number(bytes.value) < 1024 ** 5
  ? formatFileSize(Number(bytes.value)) : '')
const message = ref('')
async function copy() {
  if (!navigator.clipboard) {
    message.value = '当前环境不支持剪贴板，请手动复制。'
    return
  }
  try {
    await copyText(result.value)
    message.value = '已复制'
  } catch (error) {
    if (!(error instanceof DOMException)) throw error
    message.value = '浏览器未允许复制，请手动复制。'
  }
}
function download() {
  saveBlob(new Blob([result.value], { type: 'text/plain' }), 'size.txt')
}
</script>

<template>
  <EDemoBlock title="文件与复制" description="输入字节数，按 1024 进制显示。远端文件使用 downloadFile，已有 Blob 使用 saveBlob。"
    code="import { formatFileSize, copyText, saveBlob } from '@dwydev/eui/kit'
const size = formatFileSize(1536)
await copyText(size)
saveBlob(new Blob([size]), 'size.txt')">
    <div class="flex flex-wrap items-center gap-3">
      <EInput v-model="bytes" class="max-w-48" aria-label="字节数" inputmode="numeric" @update:model-value="message = ''" />
      <ETypography variant="small">{{ result || '请输入小于 1 PB 的非负整数字节数' }}</ETypography>
      <EButton :disabled="!result" @click="copy">复制结果</EButton>
      <EButton variant="outline" :disabled="!result" @click="download">下载文本</EButton>
      <ETypography variant="muted" role="status">{{ message }}</ETypography>
    </div>
  </EDemoBlock>
</template>
