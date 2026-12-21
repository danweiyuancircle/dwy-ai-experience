<script setup lang="ts">
import DocPage from '../../components/DocPage.vue'

import { ref } from 'vue'
import { formatInTimezone, now } from '@dwydev/eui/kit'
const timestamp = ref(now())

const content = `
## date — 日期格式化

\`\`\`ts
import { formatDate, formatDateTime, formatTime, formatRelativeTime } from '@dwydev/eui/kit'
\`\`\`

下表函数接收 \`string | number | Date\` 类型输入。

| 函数 | 输出格式 | 示例 |
|------|---------|------|
| formatDate | \`YYYY-MM-DD\` | \`2025-03-15\` |
| formatDateTime | \`YYYY-MM-DD HH:mm:ss\` | \`2025-03-15 14:30:00\` |
| formatTime | \`HH:mm\` | \`14:30\` |
| formatRelativeTime | 中文相对时间 | \`刚刚\` / \`5 分钟前\` / \`3 小时前\` / \`7 天前\` / 超过 30 天返回 \`YYYY-MM-DD\` |
`
</script>

<template>
  <ECard title="同一时刻，不同时区">
    <div class="flex flex-wrap items-center gap-4 text-sm">
      <span v-for="zone in ['UTC', 'Asia/Shanghai']" :key="zone">{{ zone }} {{ formatInTimezone(zone, timestamp) }}</span>
      <EButton size="sm" @click="timestamp = now()">取当前时间</EButton>
    </div>
  </ECard>
  <ETypography>now() 返回 Unix 毫秒数。formatTimestamp(timestamp, format) 使用本地时区，formatInTimezone(timezone, timestamp, format) 指定 IANA 时区，formatBy(date, template) 自定义格式。</ETypography>
  <DocPage :content="content" />
</template>
