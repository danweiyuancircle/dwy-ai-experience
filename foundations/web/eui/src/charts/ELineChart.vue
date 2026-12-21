<script setup lang="ts">
import ECartesianChart from './ECartesianChart.vue'
import type { ECartesianChartProps } from './types'

const props = defineProps<ECartesianChartProps>()
</script>

<template>
  <ECartesianChart v-bind="props" kind="line" />
</template>
