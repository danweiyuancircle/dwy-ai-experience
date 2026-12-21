<script setup lang="ts">
import type { OverviewLink, OverviewMetric } from '../../admin/components/data-overview/types'
import type { OverviewSection } from './overview'
import EMetricGrid from './EMetricGrid.vue'
import EStatCard from './EStatCard.vue'
import EActionLinkCard from './EActionLinkCard.vue'
/** 在指标和入口后插入详情图表，最后展示统计口径。 */
defineProps<{ metrics?: OverviewMetric[]; metricColumns?: OverviewSection['columns']; sections?: OverviewSection[]; links?: OverviewLink[]; note?: string }>()
</script>
<template>
  <div class="min-w-0 space-y-6">
    <section v-for="section in [...(metrics?.length ? [{ title: '', columns: metricColumns, metrics }] : []), ...(sections ?? [])]" :key="section.title" class="space-y-4">
      <h2 v-if="section.title" class="font-semibold">{{ section.title }}</h2>
      <EMetricGrid :columns="section.columns">
        <EStatCard v-for="item in section.metrics" :key="item.title" :title="item.title" :value="item.value" :to="item.to">
          <template v-if="item.icon" #icon><component :is="item.icon" /></template>
        </EStatCard>
      </EMetricGrid>
    </section>
    <EMetricGrid v-if="links?.length">
      <EActionLinkCard v-for="link in links" :key="link.to" :title="link.title" :description="link.description" :to="link.to">
        <template v-if="link.icon" #icon><component :is="link.icon" /></template>
      </EActionLinkCard>
    </EMetricGrid>
    <slot />
    <p v-if="note" class="text-sm text-muted-foreground">{{ note }}</p>
  </div>
</template>
