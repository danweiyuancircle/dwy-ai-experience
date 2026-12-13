<script setup lang="ts">
import { libraryGroups } from '../../data/nav-config'

const tools = libraryGroups.filter(group => group.scope === '/ekit').flatMap(group => group.items)
</script>

<template>
  <div class="max-w-4xl space-y-6">
    <ETypography variant="h3" as="h1">EKit 工具</ETypography>
    <div class="divide-y rounded-xl border">
      <RouterLink v-for="item in tools" :key="item.path" :to="item.path" class="grid gap-2 px-4 py-3 text-sm hover:bg-accent sm:grid-cols-[11rem_1fr]">
        <span class="font-medium">{{ item.name }}</span>
        <span class="break-words text-muted-foreground">{{ item.keywords }}</span>
      </RouterLink>
    </div>
  </div>
</template>
