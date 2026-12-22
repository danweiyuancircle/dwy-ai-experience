<script setup lang="ts">
import { computed, ref } from 'vue'
import { EBadge, EButton, ECard, ECardContent, ECardHeader, ECardTitle, EDataTable } from '../../src/core'
import { tables } from './menu'

/** 详情由父级按路由重建，分组选择仅在当前预览中有效。 */
const props = defineProps<{ title: string; row?: Record<string, string> }>()
const payments = tables['/admin/payments'].rows.filter(item => item.name === props.row?.name)
const catalog = tables['/admin/factor-catalog']
const initial = catalog.rows.filter(item => item.group === props.row?.name).map(item => item.name)
const members = ref([...initial])
function toggle(name: string) {
  members.value = members.value.includes(name) ? members.value.filter(item => item !== name) : [...members.value, name]
}
const channel = ref('全部')
const records = Array.from({ length: 8 }, (_, i) => ({
  date: '2026-12-19 10:' + (48 - i * 5), scene: i % 2 ? '因子看板' : '因子查询',
  channel: i % 2 ? '网页' : 'SDK', amount: 16 - i, extra: '0 B', request: 'DEMO-' + (1908 - i),
}))
const usage = computed(() => records.filter(item => channel.value === '全部' || item.channel === channel.value))
</script>

<template>
  <p v-if="!row" class="text-muted-foreground">没有找到这条示例记录。</p>
  <template v-else-if="title === '分配因子'">
    <div class="flex flex-wrap items-center gap-3">
      <h2 class="font-semibold">{{ row.name }}</h2>
      <EBadge>已选 {{ members.length }} 个因子</EBadge>
      <EButton variant="outline" size="sm" @click="members = [...initial]">重置选择</EButton>
    </div>
    <EDataTable searchable :columns="[{ key: 'choice', label: '选择' }, ...catalog.columns]" :rows="catalog.rows">
      <template #choice="{ row: factor }">
        <EButton size="sm" :variant="members.includes(factor.name) ? 'default' : 'outline'"
          :aria-pressed="members.includes(factor.name)" :aria-label="'分配 ' + factor.name" @click="toggle(factor.name)">
          {{ members.includes(factor.name) ? '已选' : '选择' }}
        </EButton>
      </template>
    </EDataTable>
    <p class="text-sm text-muted-foreground">每个因子只属于一个分组。这里只预览选择，离开页面后重置。</p>
  </template>
  <template v-else-if="title === '流量明细'">
    <div class="flex flex-wrap items-center gap-2">
      <strong class="mr-3">{{ row.name }}</strong>
      <EButton v-for="option in ['全部', 'SDK', '网页']" :key="option" :aria-pressed="channel === option"
        :variant="channel === option ? 'default' : 'outline'" size="sm" @click="channel = option">{{ option }}</EButton>
    </div>
    <div class="grid gap-3 sm:grid-cols-3">
      <ECard v-for="(value, label) in { 实扣合计: usage.reduce((sum, item) => sum + item.amount, 0) + ' MB', 请求次数: usage.length, 当前扩容包余额: row.extra }" :key="label">
        <ECardHeader>{{ label }}</ECardHeader>
        <ECardContent class="text-xl font-semibold">{{ value }}</ECardContent>
      </ECard>
    </div>
    <EDataTable :columns="[
      { key: 'date', label: '扣减时间' }, { key: 'scene', label: '场景' }, { key: 'channel', label: '渠道' },
      { key: 'amount', label: '实扣' }, { key: 'extra', label: '扩容包扣减' }, { key: 'request', label: '请求 ID' },
    ]" :rows="usage">
      <template #amount="{ value }">{{ value }} MB</template>
    </EDataTable>
  </template>
  <template v-else>
    <ECard>
      <ECardHeader><ECardTitle>{{ row.name }} · {{ row.role }}</ECardTitle></ECardHeader>
      <ECardContent class="flex flex-wrap items-center gap-3 text-sm">
        <EBadge>{{ row.status }}</EBadge>{{ row.email }} · 注册于 {{ row.created }}
      </ECardContent>
    </ECard>
    <div class="flex flex-wrap items-center gap-4 text-sm">
      <h2 class="font-semibold">流量额度</h2>
      每日流量 {{ row.quota }} · 扩容包 {{ row.extra }}
      <EButton as-child variant="outline" size="sm"><a :href="'#/admin/users/' + row.id + '/usage'">流量明细</a></EButton>
    </div>
    <h2 class="font-semibold">购买账单</h2>
    <EDataTable :rows="payments" :columns="[{ key: 'date', label: '时间' }, { key: 'product', label: '项目' }, { key: 'amount', label: '金额' }, { key: 'status', label: '支付' }]" />
    <h2 class="font-semibold">支付流水</h2>
    <EDataTable :rows="payments" :columns="tables['/admin/payments'].columns" />
  </template>
</template>
