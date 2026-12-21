<script setup lang="ts">
import { ref } from 'vue'
import type { TraceItem } from '@dwydev/eui'
import source from './ETraceDemo.vue?raw'
import EDemoBlock from '../components/DemoBlock.vue'

const items = ref<TraceItem[]>([{ id: 1, title: '解析数据', status: 'success', duration: '0.2 s' }])
</script>

<template>
  <EDemoBlock title="执行过程 · ETrace" description="items 按顺序展示，更新时保持 id 稳定。status 支持 pending、running、success、warning、error，detail 插槽可展示日志。" :code="source">
    <ETrace :items="items" />
    <EButton variant="outline" @click="items.push({ id: items.length + 1, title: '检查记录 ' + items.length, status: 'warning', detail: '缺少部门，请补全后重新导入' })">追加检查</EButton>
  </EDemoBlock>
</template>
