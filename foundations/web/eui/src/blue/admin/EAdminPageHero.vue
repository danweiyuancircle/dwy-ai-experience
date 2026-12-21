<script setup lang="ts">
import { useBlueLocale } from '../locale'
import { RouterLink, useRoute } from 'vue-router'
import { useAdminBreadcrumb } from '../../admin/composables/useAdminBreadcrumb'
import EAdminPageHeader from './EAdminPageHeader.vue'
/** 从路由元信息读取标题和层级，页面可用 pageHero 关闭。 */
withDefaults(defineProps<{ enabled?: boolean }>(), { enabled: true })
const route = useRoute()
const crumbs = useAdminBreadcrumb()
const { t } = useBlueLocale()
</script>
<template>
  <div v-if="enabled && route.meta.pageHero !== false && typeof route.meta.title === 'string' && route.meta.title" data-slot="admin-page-hero" class="mb-4 shrink-0 space-y-2">
    <nav v-if="crumbs.length > 1" :aria-label="t('面包屑', 'Breadcrumb')" class="flex flex-wrap gap-2 text-sm text-muted-foreground">
      <template v-for="(item, i) in crumbs" :key="i">
        <span v-if="i" aria-hidden="true">/</span>
        <RouterLink v-if="item.to && i < crumbs.length - 1" :to="item.to" class="hover:text-foreground">{{ item.label }}</RouterLink>
        <span v-else>{{ item.label }}</span>
      </template>
    </nav>
    <EAdminPageHeader :title="route.meta.title" :description="typeof route.meta.description === 'string' ? route.meta.description : undefined" />
  </div>
</template>
