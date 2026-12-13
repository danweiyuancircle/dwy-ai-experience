<script setup lang="ts">
import { ArrowRight, Box, LayoutDashboard, ShieldCheck, Wrench } from 'lucide-vue-next'
import { version as ui } from '../../../eui/package.json'
import { version as kit } from '../../../ekit/package.json'
import { version as admin } from '../../../eadmin/package.json'
import { version as auth } from '../../../eauth/package.json'
import { libraries, templates } from '../data/nav-config'
import ETemplatePreview from '../components/ETemplatePreview.vue'

const packages = {
  '/eui': { icon: Box, version: ui },
  '/ekit': { icon: Wrench, version: kit },
  '/admin-kit': { icon: LayoutDashboard, version: admin },
  '/auth-web': { icon: ShieldCheck, version: auth },
}
</script>

<template>
  <div class="mx-auto max-w-5xl space-y-8">
    <header class="flex items-center justify-between gap-2">
      <ETypography variant="h1" class="text-2xl font-semibold lg:text-3xl">前端概览</ETypography>
      <EButton as-child size="sm"><RouterLink to="/eui/integration">快速开始 <ArrowRight /></RouterLink></EButton>
    </header>
    <section class="space-y-3">
      <ETypography variant="h4" as="h2">基础库</ETypography>
      <div class="divide-y overflow-hidden rounded-xl border bg-card shadow-sm">
        <RouterLink v-for="lib in libraries" :key="lib.path" :to="lib.path"
          class="grid grid-cols-[1fr_auto_auto] items-center gap-x-3 gap-y-1 px-4 py-4 text-sm hover:bg-accent focus-visible:outline-offset-[-2px] sm:grid-cols-[11rem_1fr_auto_auto]">
          <span class="flex items-center gap-3 font-medium"><component :is="packages[lib.path].icon" class="size-5" />{{ lib.name }}</span>
          <span class="col-span-full row-start-2 text-muted-foreground sm:col-span-1 sm:row-start-auto">{{ lib.description }}</span>
          <span class="text-muted-foreground tabular-nums">v{{ packages[lib.path].version }}</span>
          <ArrowRight class="size-4" />
        </RouterLink>
      </div>
    </section>
    <section class="space-y-3">
      <header class="flex items-center justify-between">
        <ETypography variant="h4" as="h2">页面模板</ETypography>
        <EButton variant="link" as-child><RouterLink to="/templates">查看全部 <ArrowRight /></RouterLink></EButton>
      </header>
      <div class="grid gap-4 md:grid-cols-3">
        <RouterLink v-for="item in templates" :key="item.path" :to="item.path" class="group min-w-0 space-y-2 text-center text-sm font-medium">
          <ETemplatePreview :path="item.path" />
          <ETypography variant="small">{{ item.name }}</ETypography>
        </RouterLink>
      </div>
    </section>
    <section class="space-y-3">
      <ETypography variant="h4" as="h2">常用入口</ETypography>
      <nav class="flex flex-wrap gap-x-6 gap-y-2 text-sm [&_a:hover]:underline">
        <RouterLink to="/design">主题配置</RouterLink>
        <RouterLink to="/eui/form">表单校验</RouterLink>
        <RouterLink to="/ekit/request">请求封装</RouterLink>
        <RouterLink to="/admin-kit">分页查询</RouterLink>
      </nav>
    </section>
  </div>
</template>
