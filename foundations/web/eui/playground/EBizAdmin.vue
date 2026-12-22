<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { Users, UserCheck } from 'lucide-vue-next'
import { EButton, EPanel } from '../src/core'
import { EListToolbar, EMetricGrid, EPageTable, ERecordActions, ERecordCode, ERecordPreview, ERecordProfile, EStatCard, EStatusBadge } from '../src/admin/blocks'

const rows = Array.from({ length: 24 }, (_, i) => ({
  id: i + 1, account: 'member' + (i + 1) + '@example.com', active: i % 3 !== 2,
}))
const columns = [{ key: 'id', title: '编号' }, { key: 'account', title: '账号' }, { key: 'active', title: '状态' }, { key: 'actions', title: '操作' }]
const current = ref<typeof rows[number]>()
const open = ref(false)
const detail = ref(false)
function preview(row: typeof rows[number]) {
  current.value = row
  open.value = true
}
const options = [{ value: 'all', label: '全部' }, { value: 'active', label: '正常' }, { value: 'paused', label: '停用' }]
const filter = ref('all')
const page = ref(1)
const size = ref(5)
const selected = ref<(string | number)[]>([])
const draft = ref('')
const query = ref('')
const filtered = computed(() => rows.filter(row => row.account.includes(query.value) &&
  (filter.value === 'all' || row.active === (filter.value === 'active'))))
watch([filter, size, query], () => { page.value = 1 })
watch([filter, query], () => { selected.value = [] })
</script>

<template>
  <ERecordProfile v-if="detail && current" :title="current.account" back-label="返回列表" @back="detail = false">
    <template #meta><EStatusBadge :tone="current.active ? 'active' : 'neutral'" :label="current.active ? '正常' : '停用'" /></template>
    <template #description>成员编号 {{ current.id }}</template>
  </ERecordProfile>
  <template v-else>
  <EMetricGrid :columns="2">
    <EStatCard title="成员总数" :value="rows.length"><template #icon><Users /></template></EStatCard>
    <EStatCard title="正常账号" :value="rows.filter(row => row.active).length"><template #icon><UserCheck /></template></EStatCard>
  </EMetricGrid>
  <EPanel title="成员管理" description="EPageTable · EListToolbar · ERecordActions · ERecordPreview">
    <EPageTable v-model:page="page" v-model:page-size="size" v-model:selected-keys="selected" selectable mobile-layout="stack"
      :fill="false" :columns="columns" :page-sizes="[5, 10, 20]" :total="filtered.length"
      :data="filtered.slice((page - 1) * size, page * size)">
      <template #toolbar>
        <EListToolbar v-model="draft" v-model:filter="filter" placeholder="搜索账号" :maxlength="64" filter-label="状态"
          :options="options" @search="query = draft.trim().toLowerCase()" />
      </template>
      <template #actions><span class="text-sm text-muted-foreground">已选 {{ selected.length }} 人</span></template>
      <template #cell-id="{ value }"><ERecordCode :text="value" /></template>
      <template #cell-active="{ value }"><EStatusBadge :tone="value ? 'active' : 'neutral'" :label="value ? '正常' : '停用'" /></template>
      <template #cell-actions="{ row }">
        <ERecordActions><EButton variant="link" @click="preview(row)">速览</EButton></ERecordActions>
      </template>
    </EPageTable>
  </EPanel>
  <ERecordPreview v-if="current" v-model:open="open" title="成员速览" :fields="[
    { label: '账号', value: current.account }, { label: '编号', value: current.id },
    { label: '状态', value: current.active ? '正常' : '停用' },
  ]">
    <template #actions><EButton @click="open = false; detail = true">查看完整档案</EButton></template>
  </ERecordPreview>
  </template>
</template>
