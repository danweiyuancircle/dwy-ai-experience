<script setup lang="ts">
import { ref } from 'vue'
import { FileUp, UserPlus, Users } from 'lucide-vue-next'
import { EButton, EStatistic } from '../../src'
import { EActionLinkCard, EMetricSection, EOverviewCard } from '../../src/admin/components'

const periods = [
  { label: '近 7 天', active: 836, added: 42 },
  { label: '近 30 天', active: 1280, added: 156 },
]
const period = ref(periods[0])
</script>

<template>
  <div class="grid min-w-0 gap-5">
    <div class="flex flex-wrap gap-2">
      <EButton v-for="item in periods" :key="item.label" size="sm"
        :variant="period.label === item.label ? 'default' : 'outline'"
        :aria-pressed="period.label === item.label" @click="period = item">{{ item.label }}</EButton>
    </div>
    <EMetricSection :title="period.label + ' · 团队活跃度'">
      <div class="grid grid-cols-1 gap-3 sm:grid-cols-2" aria-live="polite">
        <EOverviewCard title="活跃成员">
          <template #icon><Users /></template>
          <EStatistic :value="period.active" suffix="人" />
        </EOverviewCard>
        <EOverviewCard title="新增成员">
          <template #icon><UserPlus /></template>
          <EStatistic :value="period.added" suffix="人" />
        </EOverviewCard>
      </div>
    </EMetricSection>
    <EMetricSection title="快捷入口">
      <div class="grid grid-cols-1 gap-3 sm:grid-cols-2">
        <EActionLinkCard title="成员管理" description="筛选和审核团队成员" to="#/play/extra/members">
          <template #icon><Users /></template>
        </EActionLinkCard>
        <EActionLinkCard title="成员导入" description="映射字段、检查数据" to="#/play/extra/import">
          <template #icon><FileUp /></template>
        </EActionLinkCard>
      </div>
    </EMetricSection>
  </div>
</template>
