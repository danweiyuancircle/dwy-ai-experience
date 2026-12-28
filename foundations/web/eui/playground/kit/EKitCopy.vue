<script setup lang="ts">
import { ref } from 'vue'
import { EPanel, EButton, ELabel, ETextarea } from '../../src/core'
import { copyText } from '../../src/kit'

const value = ref('已完成本周任务')
const status = ref('')
async function copy() {
  if (!navigator.clipboard?.writeText) {
    status.value = '当前环境不支持写入剪贴板，请使用 HTTPS 或本机页面。'
    return
  }
  try {
    await copyText(value.value)
    status.value = '已复制到剪贴板'
  } catch (error) {
    if (!(error instanceof DOMException)) throw error
    status.value = '复制失败，请检查浏览器剪贴板权限后重试。'
  }
}
</script>

<template>
  <EPanel title="复制文本" description="仅在点击时写入剪贴板，不读取已有内容。">
    <div class="grid gap-3">
      <ELabel for="kit-copy">待复制内容</ELabel>
      <ETextarea id="kit-copy" v-model="value" rows="4" @input="status = ''" />
      <div class="flex flex-wrap items-center gap-3">
        <EButton :disabled="!value" @click="copy">复制文本</EButton>
        <output class="text-sm">{{ status }}</output>
      </div>
    </div>
  </EPanel>
</template>
