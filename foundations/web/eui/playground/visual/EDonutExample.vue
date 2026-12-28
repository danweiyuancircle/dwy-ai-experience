<script setup lang="ts">
import { computed, ref } from 'vue'
import { EDonutChart } from '../../src/charts'
import { ESegmentedFilter } from '../../src/admin/blocks'

const measure = ref('requests')
const sources = [
  { key: 'web', label: '网页', requests: 11250, traffic: 42 },
  { key: 'sdk', label: 'SDK', requests: 7840, traffic: 156 },
  { key: 'app', label: '移动端', requests: 5480, traffic: 28 },
  { key: 'desktop', label: '桌面端', requests: 2630, traffic: 64 },
]
const items = computed(() => sources.map(({ key, label, requests, traffic }) => ({
  key, label, value: measure.value === 'requests' ? requests : traffic,
})))
function formatValue(value: number) {
  return measure.value === 'requests' ? value.toLocaleString('zh-CN') + ' 次' : value + ' GB'
}
</script>

<template>
  <div class="min-w-0 space-y-5">
    <div class="flex flex-wrap items-center gap-3">
      <ESegmentedFilter v-model="measure" label="统计指标" :options="[
        { value: 'requests', label: '请求次数' }, { value: 'traffic', label: '传输流量' },
      ]" />
    </div>
    <EDonutChart :label="measure === 'requests' ? '各渠道请求次数' : '各渠道传输流量'" :items="items" :format-value="formatValue" />
  </div>
</template>
