<script setup lang="ts">
import { computed, ref } from 'vue'
import { EButton, ECard, ECardContent, ECardHeader, ECardTitle, ECardDescription, EInput, EDataTable, EBadge } from '../../src/blue'

defineProps<{ path: string }>()
const groups = [
  { name: '量价因子', description: '价格动量、成交活跃度和日内波动', status: '已订阅' },
  { name: '基础指标', description: '估值和规模等基础数据', status: '免费' },
]
const factors = [
  { name: 'momentum_20', description: '近 20 个交易日的累计收益率', group: '量价因子', values: [1, 4, 3, 5, 7, 4, 10, 8, 11, 9, 14, 17] },
  { name: 'turnover_5', description: '近 5 个交易日的平均换手率', group: '量价因子', values: [1, 2, 6, 4, 9, 7, 7, 10, 14, 8, 9, 12] },
  { name: 'pe_ttm', description: '滚动市盈率', group: '基础指标', values: [1, 7, 4, 7, 4, 2, 7, 9, 7, 12, 17, 15] },
  { name: 'market_cap', description: '总市值', group: '基础指标', values: [1, 3, 2, 4, 6, 9, 8, 13, 12, 17, 11, 13] },
]
const query = new URLSearchParams(location.hash.split('?')[1])
const selected = ref(factors.find(item => item.name === query.get('factor')) ?? factors[0])
const groupId = location.hash.match(/^#\/factors\/(\d+)/)?.[1]
const group = ref(groupId ? groups[Number(groupId) - 1]?.name ?? '未知产品包' : query.get('group') || '全部产品包')
const keyword = ref('')
const visibleGroups = computed(() => groups.filter(item =>
  (item.name + item.description).includes(keyword.value) ||
  factors.some(row => row.group === item.name && row.name.includes(keyword.value))))
const months = ref(12)
const series = computed(() => selected.value.values.slice(-months.value))
const points = computed(() => series.value.map((v, i) => (i * 600 / (months.value - 1)) + ',' + (180 - v * 10)).join(' '))
</script>

<template>
  <template v-if="path === '/factors'">
    <EInput v-model="keyword" class="max-w-sm" aria-label="搜索产品包或因子" placeholder="搜索产品包或因子" />
    <div class="grid gap-4 md:grid-cols-2">
      <ECard v-for="item in visibleGroups" :key="item.name">
        <ECardHeader>
          <ECardTitle class="flex items-center justify-between">{{ item.name }}<EBadge variant="secondary">{{ item.status }}</EBadge></ECardTitle>
          <ECardDescription>{{ item.description }}</ECardDescription>
        </ECardHeader>
        <ECardContent><EButton as-child variant="outline"><a :href="'#/factors/' + (groups.indexOf(item) + 1)">查看包内因子</a></EButton></ECardContent>
      </ECard>
      <p v-if="!visibleGroups.length" class="text-sm text-muted-foreground">没有匹配的因子产品包</p>
    </div>
  </template>
  <template v-else-if="path === '/factors/all'">
    <div class="flex flex-wrap gap-2">
      <EButton v-for="item in ['全部产品包', ...groups.map(g => g.name)]" :key="item"
        :variant="group === item ? 'default' : 'outline'" size="sm" @click="group = item">{{ item }}</EButton>
    </div>
    <EDataTable searchable :rows="factors.filter(item => group === '全部产品包' || group === item.group)"
      :columns="[{ key: 'name', label: '因子名称' }, { key: 'description', label: '说明' }, { key: 'group', label: '产品包' }, { key: 'action', label: '操作' }]">
      <template #action="{ row }"><EButton variant="link" size="sm" as-child><a :href="'#/factor-board?factor=' + row.name">查看看板</a></EButton></template>
    </EDataTable>
  </template>
  <template v-else>
    <div class="flex flex-wrap items-center gap-2">
      <EButton v-for="item in factors" :key="item.name" size="sm" :variant="item.name === selected.name ? 'default' : 'outline'" @click="selected = item">{{ item.name }}</EButton>
    </div>
    <ECard>
      <ECardHeader>
        <ECardTitle>{{ selected.name }} · 多空累计收益</ECardTitle>
        <ECardDescription>{{ selected.description }} · 全 A 股 · 示例数据</ECardDescription>
      </ECardHeader>
      <ECardContent>
        <div class="mb-4 flex items-center gap-2">
          <EButton v-for="n in [3,6,12]" :key="n" size="sm" :variant="months === n ? 'secondary' : 'ghost'" @click="months = n">近 {{ n }} 个月</EButton>
        </div>
        <svg class="h-64 w-full text-primary" viewBox="0 0 600 180" preserveAspectRatio="none" role="img" :aria-label="'近 ' + months + ' 个月累计收益率 ' + series.join('%，') + '%'">
          <path v-for="y in [0,45,90,135,180]" :key="y" :d="'M0 ' + y + 'h600'" class="stroke-border" />
          <polygon :points="'0,180 ' + points + ' 600,180'" fill="currentColor" opacity=".08" />
          <polyline :points="points" fill="none" stroke="currentColor" stroke-width="2" vector-effect="non-scaling-stroke" />
        </svg>
        <div class="mt-2 flex justify-between text-xs text-muted-foreground">
          <span v-for="(value, index) in series" :key="index">{{ value }}%</span>
        </div>
      </ECardContent>
    </ECard>
  </template>
</template>
