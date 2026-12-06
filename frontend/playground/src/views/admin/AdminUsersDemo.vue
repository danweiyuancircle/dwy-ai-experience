<script setup lang="ts">
import { computed, ref } from 'vue'
import { EButton, EConfirmDialog } from '@dwydev/eui'
import { EPageTable, ERecordSearch, EStatusBadge } from '@dwydev/admin-kit/components'

const users = ref([
  { id: 1, name: '林晨', role: '管理员', active: true },
  { id: 2, name: '周宁', role: '运营', active: true },
  { id: 3, name: '沈青', role: '运营', active: false },
])
const columns = [
  { key: 'name', title: '姓名' },
  { key: 'role', title: '角色' },
  { key: 'active', title: '状态' },
  { key: 'action', title: '操作' },
]
const keyword = ref('')
const query = ref('')
const rows = computed(() => users.value.filter(user => user.name.includes(query.value)))
const selected = ref<(typeof users.value)[number]>()
const action = computed(() => selected.value?.active ? '停用' : '启用')
</script>

<template>
  <EPageTable :columns="columns" :data="rows" :filtered="Boolean(query)" :fill="false">
    <template #toolbar>
      <ERecordSearch v-model="keyword" placeholder="按姓名查询" :maxlength="32" @search="query = keyword.trim()" />
    </template>
    <template #cell-active="{ row }">
      <EStatusBadge :tone="row.active ? 'active' : 'stopped'" :label="row.active ? '已启用' : '已停用'" />
    </template>
    <template #cell-action="{ row }">
      <EButton size="sm" variant="ghost" :aria-label="(row.active ? '停用' : '启用') + row.name" @click.stop="selected = row">
        {{ row.active ? '停用' : '启用' }}
      </EButton>
    </template>
  </EPageTable>
  <EConfirmDialog
    v-if="selected"
    :open="true"
    :title="action + selected.name + '的账户？'"
    :confirm-text="action + '账户'"
    :type="selected.active ? 'warning' : 'info'"
    @confirm="selected.active = !selected.active"
    @update:open="selected = undefined"
  />
</template>
