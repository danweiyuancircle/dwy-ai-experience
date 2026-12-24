<script setup lang="ts">
import { EProgress } from '../../../core'
import EOverviewCard from '../overview-card/EOverviewCard.vue'
import type { OverviewMetric } from '../data-overview/types'

/** 主值、对照值与明细由宿主提供。趋势插槽只放展示内容，整卡共用一个跳转目标。 */
defineProps<OverviewMetric>()
</script>

<template>
  <EOverviewCard :title="title" :to="to">
    <template v-if="$slots.icon || icon" #icon><slot name="icon"><component :is="icon" /></slot></template>
    <slot>
      <div class="flex flex-wrap items-end justify-between gap-2 tabular-nums [overflow-wrap:anywhere]">
        <div class="min-w-0">
          <p v-if="label" class="mb-1 text-sm text-muted-foreground">{{ label }}</p>
          <p class="text-2xl font-semibold tracking-tight sm:text-3xl">{{ value }}
            <span v-if="suffix" class="text-sm font-normal tracking-normal text-muted-foreground">{{ suffix }}</span>
          </p>
        </div>
        <div v-if="comparison" class="ml-auto min-w-0 text-right">
          <p class="text-sm text-muted-foreground">{{ comparison.title }}</p>
          <p class="font-semibold">{{ comparison.value }}</p>
        </div>
        <slot v-else name="trend" />
      </div>
      <EProgress v-if="progress != null" :model-value="progress" :aria-label="title" class="h-1.5 bg-muted" />
      <dl v-if="details?.length" class="mt-auto grid grid-cols-2 gap-3 border-t pt-3 [overflow-wrap:anywhere]">
        <div v-for="item in details" :key="item.title">
          <dt class="text-sm text-muted-foreground">{{ item.title }}</dt>
          <dd class="mt-1 font-semibold tabular-nums">{{ item.value }}</dd>
        </div>
      </dl>
    </slot>
  </EOverviewCard>
</template>
