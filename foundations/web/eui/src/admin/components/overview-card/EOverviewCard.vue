<script setup lang="ts">
import { RouterLink } from 'vue-router'
import { ArrowUpRight } from 'lucide-vue-next'
import { ECard } from '../../../core'

/** title 用于指标卡的标题行。to 为 # 开头时直接跳转锚点，其他路径由 Vue Router 处理。 */
defineProps<{ title?: string; to?: string }>()
</script>

<template>
  <component :is="!to ? 'div' : to.startsWith('#') ? 'a' : RouterLink"
    v-bind="!to ? {} : to.startsWith('#') ? { href: to } : { to }"
    class="block h-full min-w-0 rounded-xl" :class="to && 'group focus-visible:outline-ring'">
    <ECard class="h-full gap-4 p-4 shadow-none sm:p-5" :class="to && 'transition-colors group-hover:border-primary/40'">
      <div class="flex min-w-0 items-center gap-3">
        <div v-if="$slots.icon" class="grid shrink-0 place-items-center rounded-lg bg-primary/10 text-primary"
          :class="title ? 'size-8 [&_svg]:size-4' : 'size-10 [&_svg]:size-5'" aria-hidden="true">
          <slot name="icon" />
        </div>
        <h3 v-if="title" class="min-w-0 flex-1 font-semibold [overflow-wrap:anywhere]">{{ title }}</h3>
        <div v-else class="min-w-0 flex-1"><slot /></div>
        <ArrowUpRight v-if="to" class="size-4 shrink-0 text-muted-foreground transition-colors group-hover:text-primary" aria-hidden="true" />
      </div>
      <slot v-if="title" />
    </ECard>
  </component>
</template>
