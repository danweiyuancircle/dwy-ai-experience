<script setup lang="ts">
import { computed, defineAsyncComponent, nextTick, ref, watch, watchEffect } from 'vue'
import { useDark, useEventListener, useStorage } from '@vueuse/core'
import { BookOpen, CodeXml, ExternalLink, ArrowUpRight, ChevronDown, LayoutDashboard, ChevronRight, Layers, Search, Moon, Sun } from 'lucide-vue-next'
import { EAdminLayout, EButton, EConfigProvider, EEmpty, EInput, EPageHeader, EPanel, ESelect } from '../src/core'
import defaults from '../src/theme/defaults.css?raw'
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from '../src/ui/dropdown-menu'
import api from 'virtual:eui-public-api'
import { aiExamples, groups, searchGroups, systems } from './catalog'

const EApiIndex = defineAsyncComponent(() => import('./EApiIndex.vue'))
const ESourceSheet = defineAsyncComponent(() => import('./ESourceSheet.vue'))
const EComponentPreview = defineAsyncComponent(() => import('./preview/EComponentPreview.vue'))
const ECloud = defineAsyncComponent(() => import('../cloud/ECloud.vue'))
const ETechnical = defineAsyncComponent(() => import('./ETechnical.vue'))
const EBusiness = defineAsyncComponent(() => import('./EBusiness.vue'))
const EThemePreview = defineAsyncComponent(() => import('./EThemePreview.vue'))
const home = { title: '资源目录', url: '#/play', icon: Layers }
const reference = { title: 'API 索引', url: '#/play/api', icon: BookOpen }
const menu = [home, ...groups, reference]
const pages = groups.flatMap(group => group.children)
const address = ref(location.hash || home.url)
useEventListener(window, 'hashchange', () => { address.value = location.hash || home.url })
const standalone = computed(() => address.value.startsWith('#/preview/'))
const hash = computed(() => address.value.split('?')[0].replace('#/preview/', '#/play/'))
const apiQuery = computed(() => new URLSearchParams(address.value.split('?')[1]).get('q') ?? '')
const portal = computed(() => hash.value.startsWith('#/play'))
const page = computed(() => pages.find(item => item.url === hash.value))
const demo = computed(() => page.value?.load ? page.value : undefined)
const demoView = computed(() => demo.value?.load && defineAsyncComponent(demo.value.load))
const demoProps = computed(() => demo.value?.props)
const sourceOpen = ref(false)
const fullPage = computed(() => section.value.startsWith('templates/'))
const aiPreview = computed(() => aiExamples.find(item => item.url === hash.value))
const section = computed(() => hash.value.slice('#/play/'.length))
const query = ref('')
const catalog = computed(() => groups.find(group => hash.value === '#/play/' + group.url + '/catalog'))
const apiLink = computed(() => reference.url + '?q=' + encodeURIComponent(query.value.trim()))
const matchCount = computed(() => {
  const word = query.value.trim().toLowerCase()
  if (!word) return 0
  return api.reduce((n, m) => n + m.items.filter(i => [m.path, i.name, i.kind, i.description].join(' ').toLowerCase().includes(word)).length, 0)
})
const results = computed(() => {
  const group = catalog.value
  if (!group) return searchGroups(query.value)
  return [{ ...group, children: group.children.filter(item => item.url !== hash.value) }]
})
const pageTitle = computed(() => hash.value === reference.url ? reference.title : catalog.value?.title ?? page.value?.title ?? home.title)
const overview = computed(() => hash.value === home.url && !query.value.trim())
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
  sourceOpen.value = false
  if (portal.value) document.title = pageTitle.value + ' · EUI Playground'
  nextTick(() => {
    if (hash.value === home.url && focusSearch) document.getElementById('catalog-search')?.focus()
    focusSearch = false
  })
}, { immediate: true })
</script>

<template>
  <EConfigProvider>
    <component v-if="section === 'extra/shell'" :is="demoView" @source="sourceOpen = true" />
    <div v-else-if="standalone && demo && fullPage" class="flex h-dvh min-w-0 flex-col gap-4 overflow-auto p-4">
      <component :is="demoView" :key="section" v-bind="demoProps" />
    </div>
    <ECloud v-else-if="!portal" />
    <EAdminLayout v-else style="--sidebar-width: 19rem" title="EUI" :home="home.url" :menu="menu" :active="hash" :page="pageTitle">
      <template #logo>
        <span class="grid size-8 place-items-center rounded-lg bg-primary text-primary-foreground"><Layers class="size-5" /></span>
      </template>
      <template #header>
        <template v-if="demo?.source">
          <EButton variant="ghost" size="sm" aria-label="查看源码" class="max-md:size-8 max-md:p-0" @click="sourceOpen = true">
            <CodeXml /><span class="hidden md:inline">源码</span>
          </EButton>
          <EButton v-if="fullPage" as-child variant="ghost" size="icon-sm">
            <a :href="hash.replace('#/play/', '#/preview/')" target="_blank" rel="noopener" aria-label="独立预览"><ExternalLink /></a>
          </EButton>
        </template>
        <EButton v-if="hash !== home.url" variant="ghost" size="icon-sm" aria-label="搜索组件" @click="search"><Search /></EButton>
        <DropdownMenu>
          <DropdownMenuTrigger as-child>
            <EButton variant="ghost" size="sm" aria-label="系统演示" class="max-md:hidden">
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
        <ESelect v-model="color" class="max-sm:hidden" size="sm" aria-label="主题配色" :options="themes" />
        <EButton variant="ghost" size="icon-sm" aria-label="切换明暗主题" @click="dark = !dark"><Sun v-if="dark" /><Moon v-else /></EButton>
      </template>
      <template v-if="hash === home.url || catalog">
        <div v-if="!catalog" class="flex flex-wrap items-center justify-between gap-4 pb-2">
          <div>
            <h1 class="text-2xl font-semibold tracking-tight">EUI Playground</h1>
            <p class="mt-1 text-sm text-muted-foreground">浏览组件、试用工具，或从页面模板开始。</p>
          </div>
          <div class="relative min-w-0 flex-auto sm:max-w-md">
            <Search class="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted-foreground" />
            <EInput id="catalog-search" v-model="query" class="pl-9" type="search" placeholder="搜索组件、工具、模板或 API" aria-label="搜索组件或场景" />
          </div>
        </div>
        <div v-if="overview" class="grid gap-4 pb-4 sm:grid-cols-2 xl:grid-cols-3">
          <section v-for="group in [...groups, systems]" :key="group.url" class="flex min-w-0 flex-col gap-3 rounded-xl border bg-card p-5">
            <div class="flex items-center gap-3">
              <div class="grid size-9 place-items-center rounded-lg bg-primary/10 text-primary"><component :is="group.icon" class="size-5" /></div>
              <h2 class="font-semibold">{{ group.title }}</h2>
              <span class="ml-auto text-sm tabular-nums text-muted-foreground">{{ group.children.filter(i => !i.url.endsWith('/catalog')).length }}</span>
            </div>
            <div class="flex flex-1 flex-col">
              <a v-for="item in group.children.filter(i => !i.url.endsWith('/catalog')).slice(0,3)" :key="item.url" :href="item.url"
                :target="group.url === 'systems' ? '_blank' : undefined" rel="noopener" class="flex items-center gap-2 rounded-md py-2 text-sm hover:text-primary">
                <span class="shrink-0">{{ item.title }}</span><span class="truncate text-xs text-muted-foreground">{{ item.description }}</span>
                <component :is="group.url === 'systems' ? ArrowUpRight : ChevronRight" class="ml-auto size-4 shrink-0 text-muted-foreground" />
              </a>
            </div>
            <a v-if="group.url !== 'systems'" :href="'#/play/' + group.url + '/catalog'" class="flex items-center gap-1 border-t pt-3 text-sm font-medium text-primary">查看全部{{ group.title }}<ChevronRight class="size-4" /></a>
          </section>
          <a :href="reference.url" class="flex items-center justify-between gap-4 rounded-xl border p-5 hover:bg-accent xl:col-span-3 sm:col-span-2">
            <BookOpen class="size-5 text-primary" /><span class="shrink-0 font-semibold">API 索引</span>
            <span class="mr-auto text-sm text-muted-foreground">{{ api.length }} 个包入口 · 查看导出与导入方式</span><ChevronRight class="size-4" />
          </a>
        </div>
        <a v-else-if="!catalog && matchCount" class="flex items-center gap-2 rounded-lg border px-4 py-3 text-sm hover:bg-muted" :href="apiLink">
          <BookOpen class="size-4" />查看 {{ matchCount }} 条匹配的 API <ChevronRight class="ml-auto size-4" />
        </a>
        <EPanel v-if="catalog?.url === 'business'" title="管理后台演示">
          <div class="flex flex-wrap items-center justify-between gap-4">
            <p class="max-w-2xl text-sm leading-6 text-muted-foreground">
              业务基础组件将表单、表格和弹窗组合成可复用的业务界面。你可以在下方单独试用各类组件，也可以打开完整后台，体验用户管理、支付查询和系统配置等操作。
            </p>
            <EButton as-child><a href="#/admin" target="_blank" rel="noopener noreferrer">打开管理后台<ArrowUpRight /><span class="sr-only">在新标签页打开</span></a></EButton>
          </div>
        </EPanel>
        <div v-if="!overview" class="grid min-w-0 gap-4 pb-4">
          <EPanel v-for="group in results" :key="group.url">
            <template #header>
              <h2 class="flex items-center gap-2 font-semibold"><component :is="group.icon" class="size-5 text-primary" />{{ group.title }}</h2>
            </template>
            <div class="-mx-2 grid gap-x-4 sm:grid-cols-2 xl:grid-cols-3 2xl:grid-cols-4">
              <a v-for="item in group.children" :key="item.url" :href="item.url"
                :target="group.url === 'systems' ? '_blank' : undefined" rel="noopener noreferrer"
                class="flex items-center justify-between gap-2 rounded-md px-2 py-4 text-sm hover:bg-accent focus-visible:ring-2">
                <span class="grid min-w-0 gap-1 [overflow-wrap:anywhere]"><span class="font-medium">{{ item.title }}</span>
                  <span class="text-muted-foreground">{{ item.description }}</span>
                </span>
                <component :is="group.url === 'systems' ? ArrowUpRight : ChevronRight" class="size-4 shrink-0 text-muted-foreground" />
              </a>
            </div>
          </EPanel>
        </div>
        <EEmpty v-if="!results.length && !matchCount" title="没有匹配的示例">
          <EButton variant="outline" @click="query = ''">清空搜索</EButton>
        </EEmpty>
      </template>
      <EApiIndex v-else-if="hash === reference.url" :initial="apiQuery" />
      <component v-else-if="demo && fullPage" :is="demoView" :key="section" v-bind="demoProps" />
      <EComponentPreview v-else-if="section === 'components' || section.startsWith('components/')" :component-name="section.split('/')[1]" />
      <template v-else-if="page">
        <EPageHeader :title="page.title">
          <EButton v-if="aiPreview || section === 'ai'" as-child variant="outline" size="sm"><a href="#/play/ai/catalog">全部 AI 组件</a></EButton>
        </EPageHeader>
        <EThemePreview v-if="section === 'theme' || section === 'typography' || section === 'spacing'" :key="section" :section="section" />
        <EPanel v-else-if="aiPreview" :title="page.names" :description="page.description">
          <template #action><EButton as-child variant="outline" size="sm"><a href="#/play/ai">综合对话</a></EButton></template>
          <div class="min-w-0 max-w-3xl">
            <component :is="demoView" :key="section" :name="page.names" />
          </div>
        </EPanel>
        <component v-else-if="demo" :is="demoView" :key="section" />
        <ETechnical v-if="section === 'basic' || section === 'forms' || section === 'data' || section === 'feedback'" :key="section" :section="section" />
        <EBusiness v-else-if="section === 'admin' || section === 'records' || section === 'auth' || section === 'management' || section === 'announcements' || section === 'payment' || section === 'ai'" :key="section" :section="section" />
      </template>
      <EEmpty v-else title="未找到示例"><EButton as-child><a :href="home.url">返回目录</a></EButton></EEmpty>
    </EAdminLayout>
    <ESourceSheet v-if="sourceOpen && demo?.source" v-model:open="sourceOpen" :load="demo.source" :title="pageTitle" />
  </EConfigProvider>
</template>
