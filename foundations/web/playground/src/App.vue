<script setup lang="ts">
import { ref, computed, watch, onMounted, onBeforeUnmount } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { useTheme, EConfigProvider } from '@dwydev/eui'
import { Sun, Moon, Search, Menu } from 'lucide-vue-next'
import ESidebarNav from './components/ESidebarNav.vue'
import SearchDialog from './components/SearchDialog.vue'
import { modules, getActiveModuleKey } from './data/nav-config'

const route = useRoute()
const router = useRouter()
const { isDark, toggleDark, colorTheme, setColorTheme } = useTheme()
const drawer = ref(false)
const content = ref<HTMLElement>()
watch(() => route.path, () => {
  drawer.value = false
  content.value?.scrollTo(0, 0)
})
const searchOpen = ref(false)

const themes = [
  { name: 'neutral', color: '#171717', label: 'Neutral' },
  { name: 'blue', color: '#2563eb', label: 'Blue' },
  { name: 'green', color: '#16a34a', label: 'Green' },
  { name: 'rose', color: '#e11d48', label: 'Rose' },
  { name: 'orange', color: '#ea580c', label: 'Orange' },
  { name: 'violet', color: '#7c3aed', label: 'Violet' },
  { name: 'slate', color: '#475569', label: 'Slate' },
]

const activeModuleKey = computed(() => getActiveModuleKey(route.path))
const currentModule = computed(() => modules.find((m) => m.key === activeModuleKey.value))

/** bare：全屏预览（如 @dwydev/eui/admin），不渲染门户顶栏/侧栏 */
const isBare = computed(() => route.matched.some((r) => r.meta.bare === true))

function switchModule(key: string) {
  const mod = modules.find((m) => m.key === key)
  if (mod) router.push(mod.prefix)
}

function handleKeydown(e: KeyboardEvent) {
  if (!isBare.value && !drawer.value && (e.metaKey || e.ctrlKey) && e.key === 'k') {
    e.preventDefault()
    searchOpen.value = true
  }
}

onMounted(() => document.addEventListener('keydown', handleKeydown))
onBeforeUnmount(() => document.removeEventListener('keydown', handleKeydown))
</script>

<template>
  <EConfigProvider>
  <!-- 全屏骨架预览：不套门户 chrome -->
  <router-view v-if="isBare" />

  <div v-else class="flex flex-col h-dvh">
    <!-- Top Nav -->
    <header class="flex items-center h-12 border-b bg-background px-4 shrink-0">
      <EButton variant="ghost" size="icon-sm" class="lg:hidden" aria-label="导航" @click="drawer = true"><Menu /></EButton>
      <router-link to="/" class="font-bold text-base mr-2 lg:mr-6 shrink-0">DWY Shared</router-link>

      <!-- Module Tabs -->
      <nav class="hidden lg:flex items-center gap-1">
        <button
          v-for="mod in modules"
          :key="mod.key"
          @click="switchModule(mod.key)"
          :class="[
            'px-3 py-1.5 rounded-md text-sm transition-colors',
            activeModuleKey === mod.key
              ? 'bg-accent text-accent-foreground font-medium'
              : 'hover:bg-accent text-muted-foreground',
          ]"
        >
          {{ mod.label }}
        </button>
      </nav>

      <div class="flex-1" />

      <!-- Search -->
      <button
        aria-label="搜索" @click="searchOpen = true"
        class="flex items-center gap-2 rounded-md border px-3 py-1.5 text-sm text-muted-foreground hover:bg-accent transition-colors mr-2"
      >
        <Search class="size-3.5" />
        <span class="hidden sm:inline">搜索</span>
        <EKbd class="ml-1">⌘K</EKbd>
      </button>

      <!-- Theme Colors -->
      <div class="hidden sm:flex gap-1 mr-2">
        <button
          v-for="t in themes"
          :key="t.name"
          @click="setColorTheme(t.name)"
          :class="['size-4 rounded-full border-2 transition-all', colorTheme === t.name ? 'border-foreground scale-110' : 'border-transparent']"
          :style="{ background: t.color }"
          :title="t.label" :aria-pressed="colorTheme === t.name"
        />
      </div>

      <!-- Dark Mode -->
      <button aria-label="切换明暗模式" @click="toggleDark" class="p-2 rounded-md hover:bg-accent transition-colors">
        <Sun v-if="isDark" class="size-4" />
        <Moon v-else class="size-4" />
      </button>
    </header>

    <div class="flex flex-1 overflow-hidden">
      <!-- Sidebar -->
      <ESheet v-model:open="drawer" side="left" title="导航">
        <nav class="flex flex-wrap gap-2 mb-4">
          <EButton v-for="mod in modules" :key="mod.key" size="sm" :variant="activeModuleKey === mod.key ? 'secondary' : 'ghost'" @click="switchModule(mod.key); drawer = false">{{ mod.label }}</EButton>
        </nav>
        <div class="flex gap-2 mb-4 sm:hidden">
          <button v-for="t in themes" :key="t.name" :aria-label="t.label" :aria-pressed="colorTheme === t.name" class="size-6 rounded-full" :style="{ background: t.color }" @click="setColorTheme(t.name)" />
        </div>
        <ESidebarNav v-if="currentModule" :section="currentModule" @navigate="drawer = false" />
      </ESheet>
      <aside class="hidden lg:block w-56 border-r overflow-y-auto overscroll-contain bg-background shrink-0">
        <ESidebarNav v-if="currentModule" :section="currentModule" />
      </aside>

      <!-- Main Content -->
      <main ref="content" class="min-w-0 flex-1 overflow-auto overscroll-contain p-4 md:p-8">
        <router-view />
      </main>
    </div>

    <SearchDialog v-model:open="searchOpen" />
  </div>
  </EConfigProvider>
</template>

