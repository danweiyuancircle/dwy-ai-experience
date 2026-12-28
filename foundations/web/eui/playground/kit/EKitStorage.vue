<script setup lang="ts">
import { ref } from 'vue'
import { EPanel, EButton, EInput, ELabel } from '../../src/core'
import { storage } from '../../src/kit'

const value = ref('季度报告')
const result = ref('')
function roundTrip() {
  const key = 'eui.playground.' + Date.now()
  try {
    storage.set(key, { title: value.value })
    try {
      result.value = JSON.stringify(storage.get(key))
    } finally {
      storage.remove(key)
    }
  } catch (error) {
    if (!(error instanceof DOMException)) throw error
    result.value = '浏览器未允许写入或清理，请检查站点存储设置。'
  }
}
</script>

<template>
  <EPanel title="对象存储" description="只操作临时示例键，读取后立即移除。">
    <div class="grid gap-3">
      <ELabel for="kit-title">草稿标题</ELabel>
      <div class="flex flex-wrap gap-2">
        <EInput id="kit-title" v-model="value" class="flex-1 basis-48" maxlength="120" @input="result = ''" />
        <EButton @click="roundTrip">写入并读回</EButton>
      </div>
      <ELabel>读取结果</ELabel>
      <output class="rounded-md bg-muted p-3 font-mono text-sm break-all">{{ result || '等待写入' }}</output>
    </div>
  </EPanel>
</template>
