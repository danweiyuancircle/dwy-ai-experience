<script setup lang="ts">
import { computed, ref } from 'vue'
import { ELineChart } from '../../src/charts'
import { ESegmentedFilter } from '../../src/admin/blocks'

const sample = ref('normal')
const friday = computed(() => sample.value === 'normal' ? 395 : sample.value === 'zero' ? 0 : null)
const series = computed(() => [
  { key: 'current', label: '本周', values: [216, 302, 273, 351, friday.value, 252, 286] },
  { key: 'previous', label: '上周', values: [155, 183, 236, 205, 268, 191, 212] },
])
</script>

<template>
  <div class="min-w-0 space-y-5">
    <div class="flex flex-wrap items-center gap-3">
      <ESegmentedFilter v-model="sample" label="本周五数据" :options="[
        { value: 'normal', label: '正常' }, { value: 'gap', label: '缺失' }, { value: 'zero', label: '零值' },
      ]" />
    </div>
    <ELineChart label="每日活跃人数" :categories="['一', '二', '三', '四', '五', '六', '日']" :series="series" />
  </div>
</template>
