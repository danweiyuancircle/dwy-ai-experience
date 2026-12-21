<script setup lang="ts">
import { computed, ref } from 'vue'
import { EListToolbar, EPageTable, ERecordCode, EStatusBadge } from '@dwydev/eui/admin/components'

const columns = [{ key: 'name', title: '用途' }, { key: 'id', title: '标识' }, { key: 'active', title: '状态' }, { key: 'action', title: '操作' }]
const keys = ref([
  { name: '数据导出', id: 'demo-01', active: true },
  { name: '报表同步', id: 'demo-02', active: false },
  { name: '用量监控', id: 'demo-03', active: true },
])
const keyword = ref('')
const query = ref('')
const rows = computed(() => keys.value.filter(row => row.name.includes(query.value) || row.id.includes(query.value)))
const selected = ref<(typeof keys.value)[number]>()
const action = computed(() => selected.value?.active ? '停用' : '启用')
</script>

<template>
  <EPageTable mobile-layout="stack" :data="rows" :columns="columns" :filtered="!!query" :fill="false">
    <template #toolbar>
      <EListToolbar v-model="keyword" placeholder="按用途或标识查询" :maxlength="64" @search="query = keyword.trim()" />
    </template>
    <template #cell-id="{ row }"><ERecordCode :text="row.id" /></template>
    <template #cell-active="{ row }"><EStatusBadge :tone="row.active ? 'active' : 'stopped'" :label="row.active ? '已启用' : '已停用'" /></template>
    <template #cell-action="{ row }">
      <EButton size="sm" variant="ghost" :aria-label="(row.active ? '停用' : '启用') + row.name" @click="selected = row">
        {{ row.active ? '停用' : '启用' }}
      </EButton>
    </template>
  </EPageTable>
  <EConfirmDialog v-if="selected" :open="true" :title="action + '「' + selected.name + '」？'"
    :confirm-text="action" :type="selected.active ? 'warning' : 'info'"
    @confirm="selected.active = !selected.active" @update:open="selected = undefined" />
</template>
