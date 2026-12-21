<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { ArrowUpRight, ChartNoAxesCombined, CircleHelp, Download, Menu, X } from 'lucide-vue-next'
import { EBadge, EButton, ECard, ECardContent } from '../../src/blue'
import EHome from './EHome.vue'
import EAccount from './EAccount.vue'
import { guides, nav, topics } from './pages'

/** 仅渲染公开页面，path 由 Cloud 外壳传入，不含 hash 及查询参数。 */
const props = defineProps<{ path: string }>()
const menu = ref(false)
const selected = ref(0)
watch(() => props.path, () => { menu.value = false })
const guide = computed(() => guides[props.path])
const download = computed(() => {
  const { title, intro, sections } = guide.value
  const text = ['# ' + title, intro, ...sections.map(([heading, body]) => '## ' + heading + '\n\n' + body)].join('\n\n')
  return 'data:text/markdown;charset=utf-8,' + encodeURIComponent(text)
})
const packs = [
  { size: 10, name: '轻量包', price: 2 },
  { size: 50, name: '标准包', price: 10 },
  { size: 100, name: '进阶包', price: 20 },
  { size: 500, name: '大容量包', price: 100 },
]
function goTo(index: number) {
  document.getElementById('section-' + index)?.scrollIntoView()
}
</script>

<template>
  <EAccount v-if="['/login', '/register', '/forgot-password'].includes(path)" :path="path" />
  <div v-else>
    <header class="sticky top-0 z-40 border-b bg-background/90 backdrop-blur-sm" @keydown.esc="menu = false">
      <div class="mx-auto flex h-16 max-w-7xl items-center gap-2 px-4 md:h-24 md:gap-6 md:px-6">
        <EButton class="md:hidden" variant="ghost" size="icon" aria-label="导航菜单" :aria-expanded="menu" @click="menu = !menu">
          <X v-if="menu" /><Menu v-else />
        </EButton>
        <a href="#/" class="flex items-center gap-2 font-semibold tracking-tight md:text-xl" aria-label="QuantZone 首页" @click="menu = false">
          <ChartNoAxesCombined class="size-8 rounded-lg bg-primary p-1 text-primary-foreground" />
          <span class="hidden sm:inline">QuantZone</span>
        </a>
        <nav class="gap-6 text-sm md:flex" :class="menu ? 'absolute inset-x-0 top-full grid border-b bg-background p-5 shadow-sm md:static md:border-0 md:p-0 md:shadow-none' : 'hidden'">
          <a v-for="[href, label] in nav" :key="href" :href="'#' + href" class="hover:text-primary aria-[current=page]:font-semibold aria-[current=page]:text-primary"
            :aria-current="href === path || (href === '/docs' && guide) ? 'page' : undefined" @click="menu = false">{{ label }}</a>
        </nav>
        <div class="ml-auto flex items-center gap-2">
          <EButton variant="outline" size="sm" as-child><a href="#/dashboard">控制台</a></EButton>
          <EButton variant="ghost" size="sm" class="hidden md:inline-flex" as-child><a href="#/login">登录</a></EButton>
          <EButton size="sm" as-child><a href="#/login">开始使用</a></EButton>
        </div>
      </div>
    </header>
    <main>
      <EHome v-if="path === '/'" />
      <section v-else-if="path === '/pricing'" class="mx-auto max-w-6xl px-6 py-10">
        <div class="flex items-center gap-2">
          <h1 class="text-2xl font-bold">流量包</h1>
          <a href="#/docs/traffic-pack" aria-label="流量包说明"><CircleHelp class="size-4" /></a>
          <EBadge variant="secondary">示例价格</EBadge>
        </div>
        <p class="mt-2 text-sm text-muted-foreground">加到扩容包余量，用完为止，不按日清零</p>
        <div class="my-6 rounded-lg bg-muted/60 p-5 text-sm">
          <h2 class="font-medium">下载完整历史数据需要多少流量？</h2>
          <p class="mt-2 leading-6 text-muted-foreground">{{ guides['/docs/traffic-pack'].sections[1][1] }}</p>
        </div>
        <div class="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
          <ECard v-for="pack in packs" :key="pack.size" :class="{ 'border-2 border-primary': pack.size === 100 }">
            <ECardContent class="space-y-4">
              <h2 class="flex items-center justify-between text-3xl font-semibold">{{ pack.size }}G <EBadge v-if="pack.size === 100">常买</EBadge></h2>
              <p class="text-sm text-muted-foreground">{{ pack.name }}</p>
              <div class="h-1.5 rounded-full bg-muted"><div class="h-full rounded-full bg-primary" :style="{ width: pack.size / 5 + '%' }" /></div>
              <p class="text-2xl font-semibold">¥{{ pack.price.toFixed(2) }}</p>
              <EButton as-child class="w-full"><a href="#/login">购买</a></EButton>
            </ECardContent>
          </ECard>
        </div>
      </section>
      <section v-else-if="path === '/tutorials'" class="mx-auto max-w-[63rem] px-6 py-12">
        <h1 class="text-3xl font-bold tracking-tight md:text-4xl">实战教程</h1>
        <div class="mt-6 flex gap-2 border-b">
          <EButton v-for="(topic, i) in topics" :key="topic.name" variant="ghost" :aria-pressed="selected === i" class="rounded-none aria-pressed:border-b-2 aria-pressed:border-primary aria-pressed:text-primary" @click="selected = i">{{ topic.name }}</EButton>
        </div>
        <a v-for="[title, href] in topics[selected].links" :key="title" :href="'#' + href" class="flex items-center justify-between border-b px-2 py-4 hover:bg-muted/50 hover:text-primary">{{ title }}<ArrowUpRight class="size-4" /></a>
      </section>
      <section v-else-if="guide" class="mx-auto grid max-w-7xl gap-8 px-6 py-8 lg:grid-cols-[minmax(0,1fr)_240px]">
        <article>
          <div class="flex flex-wrap items-center justify-between gap-3">
            <h1 class="text-2xl font-bold tracking-tight sm:text-3xl">{{ guide.title }}</h1>
            <EButton variant="outline" size="sm" as-child><a :href="download" :download="guide.title + '-节选.md'"><Download />下载节选</a></EButton>
          </div>
          <p class="mt-6 border-l-4 border-primary bg-muted/40 p-5 leading-7">{{ guide.intro }}</p>
          <section v-for="([heading, body], i) in guide.sections" :id="'section-' + i" :key="heading" class="mt-9 scroll-mt-32">
            <h2 class="mb-4 border-b pb-2 text-xl font-semibold">{{ heading }}</h2>
            <p class="leading-8">{{ body }}</p>
          </section>
        </article>
        <aside class="space-y-3 text-sm lg:sticky lg:top-32 lg:self-start lg:border-l lg:pl-6">
          <h2 class="font-semibold">本页目录</h2>
          <EButton v-for="([heading], i) in guide.sections" :key="heading" variant="link" class="block h-auto whitespace-normal p-0 text-left text-muted-foreground hover:text-primary" @click="goTo(i)">{{ heading }}</EButton>
          <h2 class="pt-4 font-semibold">相关文档</h2>
          <a v-for="(item, href) in guides" :key="href" :href="'#' + href" class="block text-primary">{{ item.title }}</a>
        </aside>
      </section>
    </main>
  </div>
</template>
