<script setup lang="ts">
import { computed, ref } from 'vue'
import { EBarChart } from '../../src/charts'
import { ESegmentedFilter } from '../../src/admin/blocks'

const period = ref('week')
const series = computed(() => [
  { key: 'new', label: '新增用户', values: period.value === 'week' ? [240, 172, 211, 152, 98] : [870, 655, 790, 539, 362] },
  { key: 'returning', label: '回访用户', values: period.value === 'week' ? [316, 239, 175, 206, 146] : [1102, 812, 605, 706, 484] },
])
</script>

<template>
  <div class="min-w-0 space-y-5">
    <div class="flex flex-wrap items-center gap-3">
      <ESegmentedFilter v-model="period" label="统计周期" :options="[
        { value: 'week', label: '近 7 天' }, { value: 'month', label: '近 30 天' },
      ]" />
    </div>
    <EBarChart label="各地区访问人数" :categories="['华东', '华南', '华北', '西南', '华中']" :series="series" />
  </div>
</template>
