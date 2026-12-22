<script setup lang="ts">
import { RouterLink } from 'vue-router'
import { ArrowUpRight } from 'lucide-vue-next'
import { ECard, ECardContent } from '../../core/index'
defineOptions({ components: { ECard } })
/** 单值指标。传 to 时整卡作为路由链接，icon 插槽放装饰图标。 */
defineProps<{ title: string; value: string | number; to?: string }>()
</script>
<template>
  <component :is="to ? RouterLink : 'div'" :to="to" class="group block h-full min-w-0 rounded-xl">
    <ECard class="h-full justify-center py-4" :class="to && 'transition-colors group-hover:border-primary/40'">
      <ECardContent class="flex items-center gap-2 px-4">
        <div class="mr-auto min-w-0 space-y-1">
          <slot><p class="text-sm text-muted-foreground">{{ title }}</p>
            <p class="text-2xl font-semibold tracking-tight break-words tabular-nums">{{ value }}</p>
          </slot>
        </div>
        <ArrowUpRight v-if="to" class="size-4 text-muted-foreground" />
        <div v-if="$slots.icon" class="grid size-10 shrink-0 place-items-center rounded-lg bg-primary/10 text-primary [&_svg]:size-5"><slot name="icon" /></div>
      </ECardContent>
    </ECard>
  </component>
</template>
