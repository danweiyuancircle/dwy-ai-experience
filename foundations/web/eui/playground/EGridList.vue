<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { ECard, ECardGrid, ECardTitle, EEmpty, ETooltip, EViewToggle } from '../src/core'
import { EPageTable, EListToolbar, ERecordBoard } from '../src/admin/components'

const view = ref<'grid' | 'list'>('grid')
const draft = ref('')
const query = ref('')
const products = [
  { name: '量价动量', description: '比较收盘价和成交量在不同时间区间的变化，支持按交易日查询历史排名和每日更新记录。' },
  { name: '基础指标', description: '查看每日开盘价、收盘价和成交量。' },
  { name: '日内波动', description: '对比日内最高价、最低价和振幅。' },
]
const rows = computed(() => products.filter(row => row.name.includes(query.value)))
const page = ref(1)
const size = ref(2)
watch([rows, size], () => { page.value = 1 })
</script>

<template>
  <ERecordBoard>
    <template #filters>
      <EListToolbar v-model="draft" placeholder="搜索产品名称" :maxlength="60" @search="query = draft.trim()" />
    </template>
    <template #actions><EViewToggle v-model="view" /></template>
    <EEmpty v-if="!rows.length" title="没有匹配的产品" />
    <ECardGrid v-else-if="view === 'grid'">
      <ECard v-for="row in rows" :key="row.name">
        <template #header><ECardTitle>{{ row.name }}</ECardTitle></template>
        <ETooltip overflow :lines="2" :content="row.description" class="text-sm text-muted-foreground" />
      </ECard>
    </ECardGrid>
    <EPageTable v-else class="flex-1" v-model:page="page" v-model:page-size="size" :page-sizes="[2, 5, 10]" :total="rows.length"
       row-key="name" :data="rows.slice((page - 1) * size, page * size)" mobile-layout="stack"
      :columns="[{ key: 'name', title: '产品名称' }, { key: 'description', title: '说明' }]" />
  </ERecordBoard>
</template>
