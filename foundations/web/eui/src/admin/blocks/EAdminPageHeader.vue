<script setup lang="ts">
import { EPageHeader } from '../../core/index'
/** 独立管理页面标题，无需依赖路由。 */
defineProps<{ title: string; description?: string }>()
</script>
<template>
  <EPageHeader data-slot="admin-page-header" :title="title" :description="description" />
</template>
