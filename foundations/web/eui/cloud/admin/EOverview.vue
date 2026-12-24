<script setup lang="ts">
import { computed, defineAsyncComponent, ref } from 'vue'
import { Activity, Users, Wallet } from 'lucide-vue-next'
import { ECard, ECardContent, EDataTable, EPanel, EToggleGroup, EToggleGroupItem } from '../../src/core'
import { EMetricGrid, EStatCard } from '../../src/admin/blocks'
import { dailyActivity } from './menu'
import '../../src/theme/charts.css'

const ELineChart = defineAsyncComponent(() => import('../../src/charts/ELineChart.vue'))
const days = ref(7)
const measures = { active: '活跃用户', requests: '请求量', usage: '实扣 GB' }
const measure = ref<keyof typeof measures>('active')
const rows = computed(() => dailyActivity.rows.slice(0, days.value))
const chronological = computed(() => [...rows.value].reverse())
const today = dailyActivity.rows[0]
const number = new Intl.NumberFormat('zh-CN')
const users = [
  { title: '已禁用', value: 12 }, { title: '今日注册', value: 18 },
  { title: '近 7 日注册', value: 126 }, { title: '近 30 日注册', value: 483 },
]
const usage = [
  { title: '今日活跃', value: today.active }, { title: '今日失败', value: today.failed },
  { title: '今日实扣', value: today.usage + ' GB' }, { title: '近 30 日实扣', value: '1.28 TB' },
]
const funds = [
  { title: '今日入账', value: '¥ 2,680' }, { title: '今日退款', value: '¥ 99' },
  { title: '近 30 日入账', value: '¥ 86,420' }, { title: '近 30 日退款', value: '¥ 1,380' },
]
// 卡内小图始终表示最近七天，不随下方明细区间切换。
const week = dailyActivity.rows.slice(0, 7).reverse().map(row => row.requests)
const low = Math.min(...week)
const span = Math.max(...week) - low
const points = week.map((v, i) => [i * 16, span ? 28 - (v - low) / span * 24 : 16].join(',')).join(' ')
</script>

<template>
  <EMetricGrid>
    <EStatCard title="用户" :icon="Users" label="正常用户" value="2,458" :details="users" to="#/admin/users" />
    <EStatCard title="用量" :icon="Activity" label="今日请求" :value="number.format(today.requests)" :details="usage" to="#/admin/traffic">
      <template #trend>
        <svg class="w-1/3 max-w-28 text-primary" viewBox="-1 0 98 34" role="img" aria-label="近七天请求量趋势">
          <polygon :points="'0,34 ' + points + ' 96,34'" class="fill-current opacity-10" />
          <polyline :points="points" fill="none" stroke="currentColor" stroke-width="2" />
        </svg>
      </template>
    </EStatCard>
    <EStatCard title="资金" :icon="Wallet" label="今日净收入" value="¥ 2,581" :details="funds"
      :comparison="{ title: '近 30 日净收入', value: '¥ 85,040' }" to="#/admin/payments" />
  </EMetricGrid>
  <ECard class="min-w-0 gap-4 py-5 shadow-none">
    <ECardContent class="min-w-0 space-y-4 px-4 sm:px-5">
      <div class="flex flex-wrap items-center gap-3">
        <h2 class="font-semibold">每日趋势</h2>
        <EToggleGroup type="single" :model-value="days" aria-label="统计周期" :spacing="1" class="bg-muted p-1"
          @update:model-value="value => { if (typeof value === 'number') days = value }">
          <EToggleGroupItem v-for="n in [7, 30, 90]" :key="n" :value="n" class="h-7 px-2 text-xs data-[state=on]:bg-background data-[state=on]:shadow-sm">近 {{ n }} 天</EToggleGroupItem>
        </EToggleGroup>
        <EToggleGroup type="single" :model-value="measure" aria-label="趋势指标" :spacing="1" class="ml-auto bg-muted p-1"
          @update:model-value="value => { if (value) measure = value as keyof typeof measures }">
          <EToggleGroupItem v-for="(name, key) in measures" :key="key" :value="key" class="h-7 px-2 text-xs data-[state=on]:bg-background data-[state=on]:shadow-sm">{{ name }}</EToggleGroupItem>
        </EToggleGroup>
      </div>
      <ELineChart class="[--chart-1:var(--primary)] dark:[--chart-1:var(--chart-2)]" :label="measures[measure]" :categories="chronological.map(row => row.date.slice(5).replace('-', '/'))"
        :series="[{ key: measure, label: measures[measure], values: chronological.map(row => row[measure]) }]" />
    </ECardContent>
  </ECard>
  <EPanel title="每日活跃明细" description="活跃指当天有流量扣减记录的用户。点击日期查看当天的用户。" class="min-w-0 shadow-none">
    <template #action><span class="text-sm text-muted-foreground">近 {{ days }} 天</span></template>
    <EDataTable :key="days" :columns="dailyActivity.columns" :rows="rows" :page-size="10">
      <template #date="{ value }"><a class="text-primary hover:underline" :href="'#/admin/active-users/' + value">{{ value }}</a></template>
      <template #requests="{ row }">{{ number.format(row.requests) }}</template>
      <template #usage="{ row }">{{ row.usage.toFixed(1) }} GB</template>
    </EDataTable>
  </EPanel>
</template>
