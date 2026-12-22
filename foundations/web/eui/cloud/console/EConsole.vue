<script setup lang="ts">
import { computed, ref } from 'vue'
import { ArrowUpRight, BookOpen, Boxes, ChartLine, Database, KeyRound, Package, ShoppingCart } from 'lucide-vue-next'
import { EButton, ECard, ECardContent, ECardHeader, ECardTitle, ECardDescription, EPageHeader, EDataTable, EBadge } from '../../src/core'
import EFactors from './EFactors.vue'
import EAccount from './EAccount.vue'

const props = defineProps<{ path: string; title: string }>()
const dashboard = [
  { title: '股票总数', value: '5,438', icon: ChartLine },
  { title: '因子总数', value: '1,268', icon: Boxes, url: '/factors/all' },
  { title: '今日已用 / 总配额', value: '128 MB / 1 GB', icon: Database, url: '/quota' },
]
const quota = [
  { title: '每日配额', value: '1 GB' },
  { title: '今日已用', value: '128 MB' },
  { title: '可用额度', value: '896 MB' },
]
const links = [
  { title: 'API Key', description: '创建或管理你的 API Key', url: '/keys', icon: KeyRound },
  { title: 'SDK 接入文档', description: 'Python SDK 安装、接口手册、AI 友好可下载', url: '/docs', icon: BookOpen },
  { title: '购买流量包', description: '查看并购买流量包', url: '/pricing', icon: ShoppingCart },
  { title: '因子产品包订阅', description: '查看报价并订阅因子产品包', url: '/factors', icon: Package },
]
const orders = [
  { id: 'DEMO-12002', title: '量价因子 · 月度订阅', amount: '¥ 99.00', date: '2026-12-01 12:32', status: '已支付' },
  { id: 'DEMO-12001', title: '扩容包 · 10 GB', amount: '¥ 39.00', date: '2026-12-01 09:11', status: '已取消' },
]
const records = [
  { date: '2026-12-19 15:02', channel: 'SDK', name: '股票日线', bytes: 96 },
  { date: '2026-12-19 11:24', channel: '网页', name: '因子看板', bytes: 32 },
  { date: '2026-12-18 09:32', channel: 'SDK', name: '因子数据', bytes: 180 },
  { date: '2026-11-28 14:52', channel: '网页', name: '因子看板', bytes: 45 },
]
const period = ref('本月')
const channel = ref('全部')
const rows = computed(() => records.filter(row =>
  row.date.startsWith(period.value === '本月' ? '2026-12' : '2026-11')
  && (channel.value === '全部' || row.channel === channel.value)))
const usage = computed(() => [
  { title: '实扣合计', value: rows.value.reduce((sum, row) => sum + row.bytes, 0) + ' MB' },
  { title: '请求次数', value: rows.value.length },
  { title: '当前扩容包余额', value: '0 MB' },
  { title: '失败留痕', value: 0 },
])
const metrics = computed<{ title: string; value: string | number; url?: string; icon?: typeof ChartLine }[]>(() => {
  if (props.path === '/dashboard') return dashboard
  if (props.path === '/quota') return quota
  if (props.path === '/usage') return usage.value
  return []
})
</script>

<template>
  <div class="min-w-0 space-y-5" :class="{ 'mx-auto max-w-3xl': path === '/settings' }">
    <EPageHeader :title="title">
      <EButton v-if="path === '/quota'" variant="outline" as-child><a href="#/usage">查看用量明细</a></EButton>
    </EPageHeader>
    <template v-if="path === '/usage'">
      <div class="rounded-lg border border-primary/20 bg-primary/5 p-4 text-sm">
        <strong>查询说明</strong>
        <p class="mt-1 text-muted-foreground">失败留痕计入请求次数，不计入实扣。以下为 2026 年 12 月的示例账单。</p>
      </div>
      <div class="flex flex-wrap items-center gap-2 text-sm">
        账期
        <EButton v-for="item in ['本月', '上个月']" :key="item" size="sm" :variant="period === item ? 'default' : 'outline'" @click="period = item">{{ item }}</EButton>
        <span class="ms-2">渠道</span>
        <EButton v-for="item in ['全部', 'SDK', '网页']" :key="item" size="sm" :variant="channel === item ? 'default' : 'outline'" @click="channel = item">{{ item }}</EButton>
      </div>
    </template>
    <div v-if="metrics.length" class="grid gap-4" :class="path === '/usage' ? 'sm:grid-cols-2 xl:grid-cols-4' : 'md:grid-cols-3'">
      <ECard v-for="metric in metrics" :key="metric.title" class="relative gap-2">
        <ECardHeader class="flex items-center justify-between text-sm text-muted-foreground">
          <a v-if="metric.url" :href="'#' + metric.url" class="after:absolute after:inset-0 hover:text-primary">{{ metric.title }}</a>
          <span v-else>{{ metric.title }}</span>
          <component :is="metric.icon" v-if="metric.icon" class="size-4" />
        </ECardHeader>
        <ECardContent class="text-2xl font-semibold tabular-nums">{{ metric.value }}</ECardContent>
      </ECard>
    </div>
    <div v-if="path === '/dashboard'" class="grid gap-4 md:grid-cols-2 xl:grid-cols-3">
      <a v-for="item in links" :key="item.url" :href="'#' + item.url">
        <ECard class="h-full transition-colors hover:border-primary">
          <ECardHeader class="flex items-start gap-3">
            <component :is="item.icon" class="size-9 shrink-0 rounded-lg bg-primary/10 p-2 text-primary" />
            <div class="space-y-2">
              <ECardTitle>{{ item.title }}</ECardTitle>
              <ECardDescription>{{ item.description }}</ECardDescription>
            </div>
            <ArrowUpRight class="ms-auto size-4 shrink-0 text-muted-foreground" />
          </ECardHeader>
        </ECard>
      </a>
    </div>
    <template v-else-if="path === '/quota' || path === '/factor-subscriptions'">
      <ECard>
        <ECardHeader>
          <ECardTitle>{{ path === '/quota' ? '订阅流量' : '有效订阅' }}</ECardTitle>
          <ECardDescription>各包流量合并使用，优先扣除最早到期的额度，每期剩余不结转。</ECardDescription>
        </ECardHeader>
        <ECardContent class="space-y-4">
          <p class="text-2xl font-semibold">剩余 4.5 GB</p>
          <EDataTable :columns="[{ key: 'name', label: '产品包' }, { key: 'period', label: '生效周期' }, { key: 'amount', label: '剩余 / 总额' }, { key: 'status', label: '状态' }]"
            :rows="[{ name: '量价因子', period: '2026-12-01 至 2026-12-31', amount: '4.5 GB / 5 GB', status: '生效中' }]">
            <template #status="{ value }"><EBadge>{{ value }}</EBadge></template>
          </EDataTable>
          <EButton as-child variant="outline"><a href="#/factors">查看因子产品包</a></EButton>
        </ECardContent>
      </ECard>
      <ECard v-if="path === '/quota'">
        <ECardHeader><ECardTitle>扩容包余量</ECardTitle><ECardDescription>扩容包不按日重置，用完为止。</ECardDescription></ECardHeader>
        <ECardContent class="flex items-center justify-between"><strong>0 MB</strong><a href="#/pricing" class="text-sm text-primary">去购买流量包</a></ECardContent>
      </ECard>
    </template>
    <EDataTable v-else-if="path === '/orders'" :rows="orders" searchable
      :columns="[{ key: 'id', label: '订单号' }, { key: 'title', label: '商品' }, { key: 'amount', label: '金额' }, { key: 'date', label: '创建时间' }, { key: 'status', label: '状态' }]">
      <template #status="{ value }"><EBadge :variant="value === '已支付' ? 'default' : 'secondary'">{{ value }}</EBadge></template>
    </EDataTable>
    <EDataTable v-else-if="path === '/usage'" :rows="rows" :columns="[{ key: 'date', label: '时间' }, { key: 'name', label: '接口' }, { key: 'channel', label: '渠道' }, { key: 'bytes', label: '实扣流量' }]">
      <template #bytes="{ value }">{{ value }} MB</template>
    </EDataTable>
    <EFactors v-else-if="path.startsWith('/factor')" :key="path" :path="path" />
    <EAccount v-else :key="path" :path="path" />
  </div>
</template>
