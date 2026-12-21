<script setup lang="ts">
import { libraryGroups } from '../data/nav-config'

const groups = libraryGroups.filter(group => group.scope === '/eui')
</script>

<template>
  <div class="mx-auto max-w-5xl space-y-6">
    <ETypography variant="h3" as="h1">EUI 组件</ETypography>
    <nav class="flex flex-wrap gap-4 text-sm underline">
      <RouterLink to="/eui/integration">集成指南</RouterLink>
      <RouterLink to="/design">设计系统</RouterLink>
      <RouterLink to="/templates">页面模板</RouterLink>
    </nav>
    <section v-for="group in groups" :key="group.title" class="space-y-2 border-t pt-4">
      <ETypography variant="large" as="h2">{{ group.title }}</ETypography>
      <div class="grid gap-1 sm:grid-cols-2 xl:grid-cols-3">
        <RouterLink v-for="item in group.items" :key="item.path" :to="item.path" class="rounded-md px-2 py-2 text-sm hover:bg-accent">{{ item.name }}</RouterLink>
      </div>
    </section>
  </div>
</template>
