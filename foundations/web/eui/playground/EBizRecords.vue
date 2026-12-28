<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { EPageTable } from '../src/admin/components'
import { CircleCheck, CircleAlert, ListChecks } from 'lucide-vue-next'
import { EButton, EProgress, ETooltip } from '../src/core'
import {
  EAdminPageHeader, EChartCard, EDataOverview, EListToolbar, ERecordBoard, ERecordCode,
  ERecordActions, ERecordMetric, ERecordPeriod, ERecordProfile, ERequestFeedback, EStatusBadge,
} from '../src/admin/blocks'

/** 详情模板直接进入一条任务，返回后仍可筛选和查看其他任务。 */
const props = defineProps<{ mode?: 'report' | 'detail' }>()
const records = [
  { id: 'JOB-104', name: '同步团队成员', date: '2026-12-07', count: 120, failed: 0 },
  { id: 'JOB-103', name: '归档上月全部项目的历史任务与运行日志', date: '2026-12-01', count: 80, failed: 4 },
  { id: 'JOB-102', name: '生成团队周报', date: '2026-11-30', count: 24, failed: 0 },
  { id: 'JOB-101', name: '同步团队成员', date: '2026-11-23', count: 110, failed: 11 },
]
const columns = [
  { key: 'id', title: '任务编号' }, { key: 'name', title: '任务名称' },
  { key: 'date', title: '执行日期' }, { key: 'failed', title: '结果' }, { key: 'action', title: '操作' },
]
const presets = [{ label: '全部', value: 'all' }, { label: '11 月', value: '2026-11' }, { label: '12 月', value: '2026-12' }]
const preset = ref('all')
const range = ref<[string, string] | null>(null)
const keyword = ref('')
const query = ref('')
const selected = ref<typeof records[number] | undefined>(props.mode === 'detail' ? records[0] : undefined)
const successRate = computed(() => {
  const row = selected.value
  if (row) return Math.round((row.count - row.failed) / row.count * 100)
})
const error = ref(false)
const rows = computed(() => records.filter(row => {
  const dates = range.value
  const match = dates ? row.date >= dates[0] && row.date <= dates[1] : preset.value === 'all' || row.date.startsWith(preset.value)
  return match && (row.id.toLowerCase().includes(query.value) || row.name.includes(query.value))
}))
const failures = computed(() => rows.value.filter(row => row.failed > 0).length)
const page = ref(1)
const size = ref(2)
watch([rows, size], () => { page.value = 1 })
</script>

<template>
  <ERecordProfile v-if="selected" :title="selected.name" back-label="返回任务记录" @back="selected = undefined">
    <template #meta><ERecordCode :text="selected.id" /></template>
    <template #description>执行日期 {{ selected.date }}</template>
    <EDataOverview :metrics="[
      { title: '处理总数', value: selected.count, icon: ListChecks },
      { title: '成功', value: selected.count - selected.failed, icon: CircleCheck },
      { title: '失败', value: selected.failed, icon: CircleAlert },
    ]">
      <EChartCard title="处理成功率" description="EDataOverview · EMetricGrid · EChartCard">
        <template #extra>{{ successRate }}%</template>
        <EProgress aria-label="处理成功率" :model-value="successRate" />
      </EChartCard>
    </EDataOverview>
  </ERecordProfile>
  <ERecordBoard v-else class="max-sm:[&_.record-board-filters]:basis-full">
    <template v-if="!mode" #notice>
      <EAdminPageHeader title="任务执行记录" description="ERecordBoard · ERecordPeriod · EListToolbar · ERecordMetric · ERecordProfile" />
    </template>
    <template #filters>
      <ERecordPeriod label="执行时间" :preset="preset" :presets="presets" :range="range"
        @update:preset="preset = $event; range = null" @update:range="range = $event; preset = $event ? '' : 'all'" />
      <EListToolbar v-model="keyword" placeholder="搜索任务编号或名称" :maxlength="60" @search="query = keyword.trim().toLowerCase()" />
    </template>
    <template #actions>
      <EButton variant="outline" :disabled="error" @click="error = true">模拟加载失败</EButton>
    </template>
    <template v-if="!error" #summary>
      <ERecordMetric label="任务总数" :value="rows.length" />
      <ERecordMetric label="全部成功" :value="rows.length - failures" />
      <ERecordMetric label="部分失败" :value="failures" :tone="failures ? 'danger' : 'default'" />
    </template>
    <ERequestFeedback v-if="error" error="模拟请求失败，任务记录未加载" @retry="error = false" />
    <EPageTable v-else class="flex-1" v-model:page="page" v-model:page-size="size" :page-sizes="[2, 5, 10]" :total="rows.length"
       :columns="columns" :data="rows.slice((page - 1) * size, page * size)" mobile-layout="stack">
      <template #cell-id="{ row }"><ERecordCode :text="row.id" /></template>
      <template #cell-name="{ row }"><ETooltip overflow class="max-w-48" :content="row.name" /></template>
      <template #cell-failed="{ row }">
        <EStatusBadge :tone="row.failed ? 'stopped' : 'active'" :label="row.failed ? '部分失败' : '全部成功'" />
      </template>
      <template #cell-action="{ row }">
        <ERecordActions v-slot="{ button }">
          <EButton v-bind="button" :aria-label="'查看 ' + row.id + ' 详情'" @click="selected = row">详情</EButton>
        </ERecordActions>
      </template>
    </EPageTable>
  </ERecordBoard>
</template>
