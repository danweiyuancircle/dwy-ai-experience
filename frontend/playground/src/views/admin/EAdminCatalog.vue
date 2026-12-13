<script setup lang="ts">
import { adminExamples } from '../../data/admin-catalog'
</script>

<template>
  <div class="space-y-5">
    <ETypography variant="muted">按场景查看集成效果，点击组件名称查看交互示例和源码。</ETypography>
    <div class="divide-y rounded-xl border">
      <section v-for="example in adminExamples" :key="example.view" class="grid items-start gap-2 p-4 md:grid-cols-[7rem_minmax(0,1fr)_auto]">
        <ETypography variant="small" as="h2" class="py-2">{{ example.group }}</ETypography>
        <div class="grid grid-cols-[repeat(auto-fit,minmax(min(100%,15rem),1fr))] gap-1">
          <EButton v-for="([title], name) in example.components" :key="name" class="justify-start" as-child size="sm" variant="ghost">
            <RouterLink :to="'/admin-kit/' + name">{{ title }} <code class="text-xs text-muted-foreground">{{ name }}</code></RouterLink>
          </EButton>
        </div>
        <EButton variant="outline" size="sm" as-child>
          <RouterLink :to="example.preview">查看场景</RouterLink>
        </EButton>
      </section>
    </div>
  </div>
</template>
