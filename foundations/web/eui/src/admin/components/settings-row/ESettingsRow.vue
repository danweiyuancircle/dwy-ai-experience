<script setup lang="ts">
import { ETypography } from '../../../index'

defineOptions({ name: 'ESettingsRow' })
defineProps<{
  /** 设置项名称。右侧交互控件由调用方提供对应的可访问名称。 */
  label: string
  /** 当前值或简短说明。 */
  description?: string
}>()
</script>

<template>
  <div class="flex items-center justify-between gap-4 py-3 first:pt-0 last:pb-0">
    <div class="min-w-0 flex-1">
      <ETypography variant="small" as="div" class="break-words leading-5">{{ label }}</ETypography>
      <ETypography v-if="description" variant="muted" class="mt-1 break-words">{{ description }}</ETypography>
    </div>
    <slot />
  </div>
</template>
