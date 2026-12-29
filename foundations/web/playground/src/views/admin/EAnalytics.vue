<script setup lang="ts">
import { computed, ref } from 'vue'
import { ELineChart } from '@dwydev/eui/charts'
import { ESegmented } from '@dwydev/eui'
import { EChartCard, EPageTable, ERecordMetric } from '@dwydev/eui/admin/components'

defineProps<{
  /** 概览仅展示趋势，统计页同时提供每日明细。 */
  summaryOnly?: boolean
}>()

const period = ref('7')
const periods = [{ label: '近 7 天', value: '7' }, { label: '近 14 天', value: '14' }]
const sample = [92, 76, 115, 131, 108, 96, 112, 105, 124, 119, 168, 145, 177, 181]
  .map((requests, i) => ({ date: '11/' + (i + 10), requests, failures: (i * 5) % 7 }))
const days = computed(() => sample.slice(-Number(period.value)))
const total = computed(() => days.value.reduce((sum, day) => sum + day.requests, 0))
const failed = computed(() => days.value.reduce((sum, day) => sum + day.failures, 0))
const columns = [{ key: 'date', title: '日期' }, { key: 'requests', title: '请求次数' }, { key: 'failures', title: '失败次数' }]
</script>

<template>
  <div class="space-y-6">
    <EChartCard title="请求趋势">
      <template #extra><ESegmented aria-label="统计周期" v-model="period" :options="periods" /></template>
      <div class="mb-4 grid grid-cols-3 divide-x border-b pb-4 [&>*]:px-0 max-sm:[&_.text-3xl]:text-lg">
        <ERecordMetric label="请求次数" :value="total" />
        <ERecordMetric label="失败次数" :value="failed" />
        <ERecordMetric label="成功率" :value="((1 - failed / total) * 100).toFixed(2) + '%'" />
      </div>
      <ELineChart label="每日请求次数" :categories="days.map(day => day.date)"
        :series="[{ key: 'requests', label: '请求次数', values: days.map(day => day.requests) }]" />
    </EChartCard>
    <EPageTable v-if="!summaryOnly" :columns="columns" :data="days" row-key="date" :fill="false" />
  </div>
</template>
