<script setup lang="ts">
import { computed, ref } from 'vue'
import { EPanel, EButton, EInput, ELabel, ETable } from '../../src/core'
import { now, formatTimestamp, formatInTimezone, formatRelativeTime, formatDate, formatDateTime, formatTime, formatBy } from '../../src/kit'

const stamp = ref(String(now()))
const rows = computed(() => {
  const time = Number(stamp.value)
  if (!stamp.value.trim() || !Number.isInteger(time) || !Number.isFinite(new Date(time).getTime())) return []
  return [
    { name: '本地日期', value: formatDate(time) },
    { name: '本地时间', value: formatTime(time) },
    { name: '日期与时间', value: formatDateTime(time) },
    { name: '自定义格式', value: formatBy(time, 'YYYY 年 MM 月 DD 日') },
    { name: '相对时间', value: formatRelativeTime(time) },
    { name: '本地时间戳格式化', value: formatTimestamp(time, 'YYYY-MM-DD HH:mm:ss.SSS') },
    ...['UTC', 'Asia/Shanghai', 'America/New_York'].map(name => ({ name, value: formatInTimezone(name, time) })),
  ]
})
</script>

<template>
  <EPanel title="同一时刻，不同时区">
    <div class="grid gap-3">
      <ELabel for="kit-stamp">Unix 时间戳（毫秒）</ELabel>
      <div class="flex flex-wrap gap-2">
        <EInput id="kit-stamp" v-model="stamp" inputmode="numeric" class="flex-1 basis-48" />
        <EButton variant="outline" @click="stamp = String(now())">当前时间</EButton>
      </div>
      <ETable v-if="rows.length" :data="rows" row-key="name" :columns="[{key:'name', title:'格式 / 时区'}, {key:'value', title:'结果'}]" />
      <p v-else role="alert" class="text-sm text-destructive">请输入有效的毫秒整数。</p>
    </div>
  </EPanel>
</template>
