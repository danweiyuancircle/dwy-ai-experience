<script setup lang="ts">
import { ref } from 'vue'
import { cookie } from '@dwydev/eui/kit'
import EDemoBlock from '../../components/DemoBlock.vue'

const key = 'dwy_playground_density'
const status = ref('')
function change(write: boolean) {
  try {
    if (write) cookie.set(key, 'compact', { sameSite: 'strict' })
    else cookie.remove(key)
    const value = cookie.get(key)
    status.value = value === (write ? 'compact' : undefined)
      ? (write ? '已读回 compact' : '示例 Cookie 不存在') : '操作未生效，请检查浏览器设置。'
  } catch (error) {
    if (!(error instanceof DOMException)) throw error
    status.value = '当前浏览器不允许访问 Cookie。'
  }
}
</script>

<template>
  <EDemoBlock title="Cookie" description="只操作本页专用的会话 Cookie，保存固定的密度偏好。响应式场景可用 useCookie。"
    code="import { cookie } from '@dwydev/eui/kit'
cookie.set('dwy_playground_density', 'compact', { sameSite: 'strict' })
cookie.get('dwy_playground_density')
cookie.remove('dwy_playground_density')">
    <div class="flex flex-wrap items-center gap-3">
      <EButton @click="change(true)">写入并读回</EButton>
      <EButton variant="outline" @click="change(false)">清除示例</EButton>
      <ETypography role="status" variant="muted">{{ status }}</ETypography>
    </div>
  </EDemoBlock>
</template>
