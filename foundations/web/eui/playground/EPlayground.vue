<script setup lang="ts">
import { computed, defineAsyncComponent, nextTick, ref, watch, watchEffect } from 'vue'
import { useDark, useEventListener, useStorage } from '@vueuse/core'
import { ArrowUpRight, ChevronDown, LayoutDashboard, ChevronRight, Layers, Search, Moon, Sun } from 'lucide-vue-next'
import { EAdminLayout, EButton, EConfigProvider, EEmpty, EInput, EPageHeader, EPanel, ESelect } from '../src/core'
import defaults from '../src/theme/defaults.css?raw'
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from '../src/ui/dropdown-menu'
import { aiExamples, groups, searchGroups, systems } from './catalog'

const EComponentPreview = defineAsyncComponent(() => import('./preview/EComponentPreview.vue'))
const ECloud = defineAsyncComponent(() => import('../cloud/ECloud.vue'))
const ETechnical = defineAsyncComponent(() => import('./ETechnical.vue'))
const EBusiness = defineAsyncComponent(() => import('./EBusiness.vue'))
const EThemePreview = defineAsyncComponent(() => import('./EThemePreview.vue'))
const home = { title: '组件目录', url: '#/play' }
const pages = groups.flatMap(group => group.children)
const hash = ref(location.hash || home.url)
useEventListener(window, 'hashchange', () => { hash.value = location.hash || home.url })
const portal = computed(() => hash.value.startsWith('#/play'))
const page = computed(() => pages.find(item => item.url === hash.value))
const aiPreview = computed(() => {
  const example = aiExamples.find(item => item.url === hash.value)
  return example && defineAsyncComponent(example.load)
})
const section = computed(() => hash.value.slice('#/play/'.length))
const query = ref('')
const catalog = computed(() => groups.find(group => hash.value === '#/play/' + group.url + '/catalog'))
const results = computed(() => {
  const group = catalog.value
  if (!group) return searchGroups(query.value)
  return [{ ...group, children: group.children.filter(item => item.url !== hash.value) }]
})
const pageTitle = computed(() => page.value?.title ?? home.title)
let focusSearch = false
function search() {
  focusSearch = true
  location.hash = home.url
  query.value = ''
}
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
  if (portal.value) document.title = pageTitle.value + ' · EUI Playground'
  nextTick(() => {
    if (hash.value === home.url && focusSearch) document.getElementById('catalog-search')?.focus()
    focusSearch = false
    document.querySelector('[data-sidebar="menu-sub-button"][aria-current="page"]')?.scrollIntoView({ block: 'nearest' })
  })
}, { immediate: true })
</script>

<template>
  <EConfigProvider>
    <ECloud v-if="!portal" />
    <EAdminLayout v-else title="EUI" :home="home.url" :menu="groups" :active="hash" :page="pageTitle"
      class="[&>main>header]:sticky [&>main>header]:top-0 [&>main>header]:z-20 [&>main>header]:bg-background">
      <template #logo>
        <span class="grid size-8 place-items-center rounded-lg bg-primary text-primary-foreground"><Layers class="size-5" /></span>
      </template>
      <template #header>
        <EButton v-if="hash !== home.url" variant="ghost" size="icon-sm" aria-label="搜索组件" @click="search"><Search /></EButton>
        <DropdownMenu>
          <DropdownMenuTrigger as-child>
            <EButton variant="ghost" size="sm" aria-label="系统演示" class="max-md:size-8 max-md:p-0">
              <LayoutDashboard class="md:hidden" /><span class="hidden md:inline">系统演示</span><ChevronDown class="hidden md:block" />
            </EButton>
          </DropdownMenuTrigger>
          <DropdownMenuContent align="end" class="w-44">
            <DropdownMenuItem v-for="item in systems.children" :key="item.url" as-child>
              <a :href="item.url" target="_blank" rel="noopener noreferrer">
                {{ item.title }}<ArrowUpRight class="ml-auto" /><span class="sr-only">在新标签页打开</span>
              </a>
            </DropdownMenuItem>
          </DropdownMenuContent>
        </DropdownMenu>
        <ESelect v-model="color" size="sm" aria-label="主题配色" :options="themes" />
        <EButton variant="ghost" size="icon-sm" aria-label="切换明暗主题" @click="dark = !dark"><Sun v-if="dark" /><Moon v-else /></EButton>
      </template>
      <template v-if="hash === home.url || catalog">
        <EPageHeader :title="catalog ? pageTitle : 'EUI Playground'">
          <EInput v-if="!catalog" id="catalog-search" v-model="query" type="search" placeholder="搜索组件或场景" aria-label="搜索组件或场景" />
        </EPageHeader>
        <EPanel v-if="catalog?.url === 'business'" title="管理后台演示">
          <div class="flex flex-wrap items-center justify-between gap-4">
            <p class="max-w-2xl text-sm leading-6 text-muted-foreground">
              业务基础组件将表单、表格和弹窗组合成可复用的业务界面。你可以在下方单独试用各类组件，也可以打开完整后台，体验用户管理、支付查询和系统配置等操作。
            </p>
            <EButton as-child><a href="#/admin" target="_blank" rel="noopener noreferrer">打开管理后台<ArrowUpRight /><span class="sr-only">在新标签页打开</span></a></EButton>
          </div>
        </EPanel>
        <div class="grid min-w-0 gap-4">
          <EPanel v-for="group in results" :key="group.url">
            <template #header>
              <h2 class="flex items-center gap-2 font-semibold"><component :is="group.icon" class="size-5 text-primary" />{{ group.title }}</h2>
            </template>
            <div class="-mx-2 grid gap-x-4 sm:grid-cols-2 xl:grid-cols-3 2xl:grid-cols-4">
              <a v-for="item in group.children" :key="item.url" :href="item.url"
                :target="group.url === 'systems' ? '_blank' : undefined" rel="noopener noreferrer"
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
      <EComponentPreview v-else-if="section === 'components' || section.startsWith('components/')" :component-name="section.split('/')[1]" />
      <template v-else-if="page">
        <EPageHeader :title="page.title">
          <EButton v-if="aiPreview || section === 'ai'" as-child variant="outline" size="sm"><a href="#/play/ai/catalog">全部 AI 组件</a></EButton>
        </EPageHeader>
        <EThemePreview v-if="section === 'theme' || section === 'typography' || section === 'spacing'" :key="section" :section="section" />
        <EPanel v-else-if="aiPreview" :title="page.names" :description="page.description">
          <template #action><EButton as-child variant="outline" size="sm"><a href="#/play/ai">综合对话</a></EButton></template>
          <div class="min-w-0 max-w-3xl">
            <component :is="aiPreview" :key="section" :name="page.names" />
          </div>
        </EPanel>
        <ETechnical v-if="section === 'basic' || section === 'forms' || section === 'data' || section === 'feedback'" :key="section" :section="section" />
        <EBusiness v-else-if="section === 'admin' || section === 'records' || section === 'auth' || section === 'management' || section === 'payment' || section === 'ai'" :key="section" :section="section" />
      </template>
      <EEmpty v-else title="未找到示例"><EButton as-child><a :href="home.url">返回目录</a></EButton></EEmpty>
    </EAdminLayout>
  </EConfigProvider>
</template>
