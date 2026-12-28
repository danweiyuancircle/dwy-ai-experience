<script setup lang="ts">
import { computed, ref } from 'vue'
import { useRoute } from 'vue-router'
import { ETooltip } from '@dwydev/eui'
import { EPageTable, ERecordActions, ERecordBoard, ERecordCode, ERecordPeriod, ERecordProfile } from '@dwydev/eui/admin/components'

const route = useRoute()
const plans = [
  { id: 'P-001', title: '基础版', date: '2026-03-12', description: '适用于个人项目，包含基础数据服务' },
  { id: 'P-002', title: '团队版', date: '2026-04-09', description: '适用于多人协作，包含团队管理与数据导出' },
  { id: 'P-003', title: '专业版', date: '2026-04-26', description: '适用于专业分析，包含扩展数据服务、历史数据导出和团队权限管理' },
]
const columns = [{ key: 'id', title: '编号' }, { key: 'title', title: '套餐' }, { key: 'description', title: '说明' }, { key: 'date', title: '上线日期' }]
const selected = ref<typeof plans[number]>()
const preset = ref('all')
const range = ref<[string, string] | null>(null)
const presets = [{ label: '全部', value: 'all' }, { label: '2026 年 4 月', value: 'april' }]
const rows = computed(() => {
  const dates = range.value
  return dates ? plans.filter(row => row.date >= dates[0] && row.date <= dates[1]) : plans
})
</script>

<template>
  <div class="space-y-4">
    <template v-if="route.path === '/scenarios'">
      <ETypography variant="h3" as="h1">业务场景 · 套餐管理</ETypography>
      <ETypography variant="muted">按上线日期筛选，点击套餐查看详情。返回时保留筛选条件。</ETypography>
    </template>
    <ERecordProfile v-if="selected" :title="selected.title" back-label="返回列表" @back="selected = undefined">
      <template #meta><ERecordCode :text="selected.id" />{{ selected.date }}</template>
      <template #description>{{ selected.description }}</template>
    </ERecordProfile>
    <ERecordBoard v-else>
      <template #filters>
        <div class="flex flex-wrap items-center gap-2">
          <ERecordPeriod label="上线日期" :presets="presets" :preset="preset" :range="range"
            @update:preset="preset = $event; range = $event === 'all' ? null : ['2026-04-01', '2026-04-30']"
            @update:range="range = $event; preset = ''" />
          <ETypography variant="muted" class="ml-auto tabular-nums">共 {{ rows.length }} 个套餐</ETypography>
        </div>
      </template>
      <EPageTable mobile-layout="stack" :columns="columns" :data="rows" :filtered="!!range" :fill="false">
        <template #cell-id="{ row }"><ERecordCode :text="row.id" /></template>
        <template #cell-title="{ row }">
          <ERecordActions v-slot="{ button }">
            <EButton v-bind="button" @click="selected = row">{{ row.title }}</EButton>
          </ERecordActions>
        </template>
        <template #cell-description="{ row }"><ETooltip overflow class="max-w-48" :content="row.description" /></template>
      </EPageTable>
    </ERecordBoard>
  </div>
</template>
