<script setup lang="ts">
import { ref } from 'vue'
import { Activity, ArrowDownLeft, ArrowUpRight, CalendarDays, CalendarRange, CircleX, Database, HardDrive, Hash, UserPlus, Users, UserX, Wallet } from 'lucide-vue-next'
import { EButton, ECard, ECardContent, ECardHeader, ECardTitle, ECardDescription, EDataTable } from '../../src/blue'
import { dailyActivity } from './menu'

const days = ref(7)
const sections = [
  { title: '用户', url: '/admin/users', items: [
    { label: '正常用户', value: '2,458', icon: Users },
    { label: '已禁用', value: '12', icon: UserX },
    { label: '今日注册', value: '18', icon: UserPlus },
    { label: '近 7 日注册', value: '126', icon: CalendarDays },
    { label: '近 30 日注册', value: '483', icon: CalendarRange },
  ] },
  { title: '用量', url: '/admin/traffic', items: [
    { label: '今日活跃', value: '328', icon: Activity },
    { label: '今日请求', value: '36,528', icon: Hash },
    { label: '今日失败', value: '12', icon: CircleX },
    { label: '今日实扣', value: '48.6 GB', icon: HardDrive },
    { label: '近 30 日实扣', value: '1.28 TB', icon: Database },
  ] },
  { title: '今日资金', url: '/admin/payments', items: [
    { label: '今日入账', value: '¥ 2,680', icon: ArrowDownLeft },
    { label: '今日退款', value: '¥ 99', icon: ArrowUpRight },
    { label: '今日净收入', value: '¥ 2,581', icon: Wallet },
  ] },
  { title: '近 30 日资金', url: '/admin/payments', items: [
    { label: '近 30 日入账', value: '¥ 86,420', icon: ArrowDownLeft },
    { label: '近 30 日退款', value: '¥ 1,380', icon: ArrowUpRight },
    { label: '近 30 日净收入', value: '¥ 85,040', icon: Wallet },
  ] },
]
</script>

<template>
  <section v-for="section in sections" :key="section.title" class="space-y-3">
    <h2 class="text-base font-semibold">{{ section.title }}</h2>
    <div :class="['grid gap-3', section.items.length === 5 ? 'grid-cols-2 sm:grid-cols-3 xl:grid-cols-5' : 'sm:grid-cols-3']">
      <a v-for="item in section.items" :key="item.label" :href="'#' + section.url" class="rounded-xl">
        <ECard class="h-full py-4 transition-colors hover:border-primary/60">
          <ECardContent class="space-y-2 px-4">
            <div class="flex items-center justify-between gap-1 text-sm text-muted-foreground">
              {{ item.label }}<component :is="item.icon" class="size-4 shrink-0 text-primary" />
            </div>
            <div class="text-xl font-semibold tracking-tight tabular-nums xl:text-2xl">{{ item.value }}</div>
          </ECardContent>
        </ECard>
      </a>
    </div>
  </section>
  <ECard>
    <ECardHeader class="flex flex-wrap items-center justify-between gap-3">
      <div class="space-y-1">
        <ECardTitle>每日日活</ECardTitle>
        <ECardDescription>活跃指当天有流量扣减记录的用户。点击日期查看当天的用户。</ECardDescription>
      </div>
      <div class="flex gap-1">
        <EButton v-for="n in [7, 30, 90]" :key="n" size="sm" :variant="days === n ? 'default' : 'outline'" :aria-pressed="days === n" @click="days = n">近 {{ n }} 天</EButton>
      </div>
    </ECardHeader>
    <ECardContent class="min-w-0">
      <EDataTable :key="days" :columns="dailyActivity.columns" :rows="dailyActivity.rows.slice(0, days)" :page-size="10">
        <template #date="{ value }"><a class="text-primary hover:underline" :href="'#/admin/active-users/' + value">{{ value }}</a></template>
      </EDataTable>
    </ECardContent>
  </ECard>
</template>
