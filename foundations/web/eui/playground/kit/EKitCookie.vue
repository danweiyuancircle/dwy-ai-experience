<script setup lang="ts">
import { ref } from 'vue'
import { EPanel, EButton, ELabel, ESelect } from '../../src/core'
import { cookie } from '../../src/kit'

const density = ref('compact')
const options = [{ label: '紧凑', value: 'compact' }, { label: '舒适', value: 'comfortable' }]
const result = ref('等待写入')
function check() {
  const key = 'eui_demo_' + Math.random().toString(36).slice(2)
  const scope = { path: location.pathname, sameSite: 'strict' } as const
  try {
    cookie.set(key, density.value, scope)
    try {
      const value = cookie.get(key)
      result.value = value === density.value ? '读回值为 ' + value : '未读到示例值，请检查 Cookie 设置。'
    } finally {
      cookie.remove(key, scope)
    }
  } catch (error) {
    if (!(error instanceof DOMException)) throw error
    result.value = '浏览器不允许操作 Cookie。'
  }
}
</script>

<template>
  <EPanel title="会话 Cookie" description="仅写入并读回本次生成的示例键，完成后立即清除。">
    <div class="grid gap-3">
      <ELabel for="kit-density">列表密度</ELabel>
      <div class="flex flex-wrap items-center gap-2">
        <ESelect id="kit-density" v-model="density" :options="options" class="w-44" @update:model-value="result = '等待写入'" />
        <EButton @click="check">写入并读回</EButton>
      </div>
      <output class="rounded-md bg-muted p-3 text-sm">{{ result }}</output>
    </div>
  </EPanel>
</template>
