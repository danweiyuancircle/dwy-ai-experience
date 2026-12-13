<script setup lang="ts">
import { ref } from 'vue'
import { ERequestFeedback, EStatusBadge, type StatusTone } from '@dwydev/admin-kit/components'

const labels: Record<StatusTone, string> = {
  identity: '管理员', neutral: '普通用户', active: '已启用', pending: '待处理',
  stopped: '已停用', error: '失败', refund: '已退款',
}
const state = ref('error')
</script>

<template>
  <div class="space-y-5">
    <ETypography as="h2" class="font-semibold">状态徽章</ETypography>
    <div class="flex flex-wrap gap-2">
      <EStatusBadge v-for="(label, tone) in labels" :key="tone" :tone="tone" :label="label" />
    </div>
    <ESeparator />
    <ETypography as="h2" class="font-semibold">请求与重试</ETypography>
    <div class="flex flex-wrap gap-2">
      <EButton variant="outline" size="sm" @click="state = 'loading'">加载中</EButton>
      <EButton variant="outline" size="sm" @click="state = 'error'">加载失败</EButton>
      <EButton variant="outline" size="sm" @click="state = 'idle'">清除</EButton>
    </div>
    <ERequestFeedback :loading="state === 'loading'" :error="state === 'error' ? '示例数据加载失败' : ''" @retry="state = 'retry'" />
    <ETypography v-if="state === 'retry'" role="status">已收到重试事件，预览不会发送请求。</ETypography>
  </div>
</template>
