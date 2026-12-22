<script setup lang="ts">
import { useBlueLocale } from '../../core/locale'
import { EAlert, EButton, ESpinner } from '../../core/index'
/** 请求中隐藏旧错误，重试回调由页面执行。 */
defineProps<{ loading?: boolean; error?: string }>()
defineEmits<{ retry: [] }>()
const { t } = useBlueLocale()
</script>
<template>
  <div v-if="loading" class="flex items-center justify-center gap-2 p-8 text-sm text-muted-foreground" role="status">
    <ESpinner />{{ t('正在加载…', 'Loading…') }}
  </div>
  <div v-else-if="error" class="space-y-3">
    <EAlert :title="error" variant="destructive" />
    <EButton data-testid="retry" size="sm" variant="outline" @click="$emit('retry')">{{ t('重新加载', 'Retry') }}</EButton>
  </div>
</template>
