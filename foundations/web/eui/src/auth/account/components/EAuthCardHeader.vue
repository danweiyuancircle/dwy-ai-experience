<!--
  EAuthCardHeader 认证卡片标题区
  统一任务标题 + 可选副文案层级，避免各页各自写 h1/h2 间距不一致。
-->
<script setup lang="ts">
defineProps<{
  /** 卡片主标题，如「登录」「创建账号」 */
  title: string
  /** 副文案，说明本页目的；可选 */
  description?: string
}>()
</script>

<template>
  <div class="mb-6 text-center">
    <h1 class="text-xl font-semibold tracking-tight text-foreground">
      {{ title }}
    </h1>
    <p v-if="description" class="mt-2 text-sm text-muted-foreground">
      {{ description }}
    </p>
  </div>
</template>
