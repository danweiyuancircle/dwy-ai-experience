<script setup lang="ts">
import { computed } from 'vue'
import { useRoute } from 'vue-router'
import type { ModuleConfig } from '../data/nav-config'

const props = defineProps<{
  /** 当前模块的文档目录，抽屉和桌面侧栏共用。 */
  section: ModuleConfig
}>()
defineEmits<{ navigate: [] }>()
const route = useRoute()
const groups = computed(() => props.section.categories.filter(({ scope }) =>
  !scope || route.path === scope || route.path.startsWith(scope + '/')))
</script>

<template>
  <nav aria-label="文档目录" class="p-2">
    <section v-for="category in groups" :key="category.title" class="mb-4">
      <ETypography variant="muted" as="h2" class="px-3 py-1 text-xs font-medium">{{ category.title }}</ETypography>
      <RouterLink v-for="item in category.items" :key="item.path" :to="item.path"
        class="block rounded-md px-3 py-1.5 text-sm hover:bg-accent"
        exact-active-class="bg-accent text-accent-foreground font-medium" @click="$emit('navigate')">
        {{ item.name }}
      </RouterLink>
    </section>
  </nav>
</template>
