<script setup lang="ts">
import { defineAsyncComponent } from 'vue'

/** 跟随 Playground 导航按需挂载，离开示例时释放本地数据。 */
defineProps<{ section: 'auth' | 'management' | 'announcements' | 'payment' | 'admin' | 'records' | 'ai' }>()
const examples = {
  ai: defineAsyncComponent(() => import('./EBizAI.vue')),
  auth: defineAsyncComponent(() => import('./EBizAuth.vue')),
  management: defineAsyncComponent(() => import('./EBizManagement.vue')),
  announcements: defineAsyncComponent(() => import('./EBizAnnouncements.vue')),
  payment: defineAsyncComponent(() => import('./EBizPayment.vue')),
  admin: defineAsyncComponent(() => import('./EBizAdmin.vue')),
  records: defineAsyncComponent(() => import('./EBizRecords.vue')),
}
</script>

<template>
  <div class="min-w-0 space-y-5">
    <p class="text-sm text-muted-foreground">本地演示数据，离开示例后重置。操作不会发送到服务器。</p>
    <component :is="examples[section]" />
  </div>
</template>
