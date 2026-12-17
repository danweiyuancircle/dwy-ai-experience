<script setup lang="ts">
import { EAvatar, EBadge, ECard, ETypography } from '../../../index'

defineOptions({ name: 'EAccountSummary' })
defineProps<{
  /** 展示名称，头像缺失时取首字符。 */
  name: string
  /** 已由宿主确认可展示的账号或邮箱。 */
  description?: string
  /** 角色文案，只负责展示。 */
  role?: string
  /** 头像地址。 */
  avatar?: string
}>()
</script>

<template>
  <ECard class="py-4 shadow-none">
    <div class="flex items-center gap-3 sm:gap-4">
      <EAvatar size="lg" :src="avatar" :fallback="Array.from(name)[0]" />
      <div class="min-w-0 flex-1">
        <ETypography variant="large" class="break-all">{{ name }}</ETypography>
        <ETypography v-if="description" variant="muted" class="break-all">{{ description }}</ETypography>
      </div>
      <EBadge v-if="role" variant="secondary" class="max-w-[40%] whitespace-normal break-all">{{ role }}</EBadge>
    </div>
  </ECard>
</template>
