<script setup lang="ts">
import { computed, defineAsyncComponent, ref, watch, watchEffect } from 'vue'
import { useDark, useEventListener, useStorage } from '@vueuse/core'
import { ArrowLeft, ArrowUpRight, ChevronRight, Grid2X2, Layers, Moon, Sun } from 'lucide-vue-next'
import { EAdminLayout, EButton, EConfigProvider, EEmpty, EInput, EPageHeader, EPanel, ESelect } from '../src/core'
import defaults from '../src/theme/defaults.css?raw'
import { groups, searchGroups } from './catalog'

const EComponentPreview = defineAsyncComponent(() => import('./preview/EComponentPreview.vue'))
const ECloud = defineAsyncComponent(() => import('../cloud/ECloud.vue'))
const ETechnical = defineAsyncComponent(() => import('./ETechnical.vue'))
const EBusiness = defineAsyncComponent(() => import('./EBusiness.vue'))
const home = { title: '全部示例', icon: Grid2X2, url: '#/play' }
const menu = [home, ...groups]
const pages = groups.flatMap(group => group.children)
const hash = ref(location.hash || home.url)
useEventListener(window, 'hashchange', () => { hash.value = location.hash || home.url })
const portal = computed(() => hash.value.startsWith('#/play'))
const page = computed(() => pages.find(item => item.url === hash.value))
const section = computed(() => hash.value.slice('#/play/'.length))
const query = ref('')
const results = computed(() => searchGroups(query.value))
const dark = useDark({ storageKey: 'eui-cloud-mode', initialValue: 'light' })
const color = useStorage('eui-playground-color', 'blue')
const themes = Array.from(defaults.matchAll(/^\.theme-([a-z-]+) \{/gm), ([, value]) => ({
  value, label: value[0].toUpperCase() + value.slice(1),
}))
watchEffect(onCleanup => {
  const selected = themes.find(item => item.value === color.value)
  if (!selected) return
  const name = 'theme-' + selected.value
  document.documentElement.classList.add(name)
  onCleanup(() => document.documentElement.classList.remove(name))
})
watch(hash, () => {
  window.scrollTo(0, 0)
  if (portal.value) document.title = (page.value?.title ?? home.title) + ' · EUI Blue Playground'
}, { immediate: true })
</script>

<template>
  <EConfigProvider>
    <EComponentPreview v-if="section === 'components' || section.startsWith('components/')" :component-name="section.split('/')[1]">
      <ESelect v-model="color" size="sm" aria-label="主题配色" :options="themes" />
      <EButton variant="ghost" size="icon-sm" aria-label="切换明暗主题" @click="dark = !dark"><Sun v-if="dark" /><Moon v-else /></EButton>
    </EComponentPreview>
    <ECloud v-else-if="!portal">
      <template #portal>
        <EButton variant="ghost" size="sm" as-child>
          <a :href="home.url" aria-label="返回 Playground"><ArrowLeft /><span class="hidden sm:inline">Playground</span></a>
        </EButton>
      </template>
    </ECloud>
    <EAdminLayout v-else title="EUI Blue" :home="home.url" :menu="menu" :active="hash" :page="page?.title ?? home.title">
      <template #logo>
        <span class="grid size-8 place-items-center rounded-lg bg-primary text-primary-foreground"><Layers class="size-5" /></span>
      </template>
      <template #header>
        <ESelect v-model="color" size="sm" aria-label="主题配色" :options="themes" />
        <EButton variant="ghost" size="icon-sm" aria-label="切换明暗主题" @click="dark = !dark"><Sun v-if="dark" /><Moon v-else /></EButton>
      </template>
      <template v-if="hash === home.url">
        <EPageHeader title="EUI Blue Playground">
          <EInput v-model="query" type="search" placeholder="搜索组件或场景" aria-label="搜索组件或场景" />
        </EPageHeader>
        <div class="grid gap-4 xl:grid-cols-2 2xl:grid-cols-4">
          <EPanel v-for="group in results" :key="group.url">
            <template #header>
              <h2 class="flex items-center gap-2 font-semibold"><component :is="group.icon" class="size-5 text-primary" />{{ group.title }}</h2>
            </template>
            <div class="-mx-2 divide-y">
              <a v-for="item in group.children" :key="item.url" :href="item.url"
                class="flex items-center justify-between gap-2 rounded-md px-2 py-4 text-sm hover:bg-accent focus-visible:ring-2">
                <span class="grid gap-1"><span class="font-medium">{{ item.title }}</span>
                  <span class="text-muted-foreground">{{ item.description }}</span>
                </span>
                <component :is="group.url === 'systems' ? ArrowUpRight : ChevronRight" class="size-4 shrink-0 text-muted-foreground" />
              </a>
            </div>
          </EPanel>
        </div>
        <EEmpty v-if="!results.length" title="没有匹配的示例">
          <EButton variant="outline" @click="query = ''">清空搜索</EButton>
        </EEmpty>
      </template>
      <template v-else-if="page">
        <EPageHeader :title="page.title" />
        <ETechnical v-if="section === 'basic' || section === 'forms' || section === 'data' || section === 'feedback'" :key="section" :section="section" />
        <EBusiness v-else-if="section === 'admin' || section === 'records' || section === 'auth' || section === 'management' || section === 'payment'" :key="section" :section="section" />
      </template>
      <EEmpty v-else title="未找到示例"><EButton as-child><a :href="home.url">返回目录</a></EButton></EEmpty>
    </EAdminLayout>
  </EConfigProvider>
</template>
