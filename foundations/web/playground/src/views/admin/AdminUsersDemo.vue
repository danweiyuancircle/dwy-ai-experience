<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { EButton, EConfirmDialog } from '@dwydev/eui'
import { usePagedList } from '@dwydev/eui/admin/composables'
import { EPageTable, ERecordProfile, EListToolbar, EStatusBadge } from '@dwydev/eui/admin/components'

const props = defineProps<{
  /** 详情文档直接展示首条记录，仍可返回列表。 */
  showProfile?: boolean
}>()

const names = ['林晨', '周宁', '沈青', '许安', '李青', '吴雨']
const users = ref(Array.from({ length: 46 }, (_, index) => ({
  id: index + 1,
  name: names[index % names.length] + (index < names.length ? '' : Math.floor(index / names.length) + 1),
  role: index % 6 ? '运营' : '管理员',
  active: index % 3 !== 2,
})))
const columns = [
  { key: 'id', title: '编号' },
  { key: 'name', title: '姓名' },
  { key: 'role', title: '角色' },
  { key: 'active', title: '状态' },
  { key: 'action', title: '操作' },
]
const keyword = ref('')
const status = ref('all')
const options = [{ label: '全部状态', value: 'all' }, { label: '已启用', value: 'active' }, { label: '已停用', value: 'stopped' }]
const { items, page, pageSize, total, loading, keyword: query, load, setPageSize } = usePagedList({
  pageSize: 20,
  async fetcher({ page, pageSize, keyword }) {
    const rows = users.value.filter(user =>
      (!keyword || user.name.includes(keyword)) &&
      (status.value === 'all' || user.active === (status.value === 'active')))
    return { items: rows.slice((page - 1) * pageSize, page * pageSize), total: rows.length }
  },
})
watch(status, () => load(1), { immediate: true })
const selected = ref<(typeof users.value)[number]>()
const profile = ref<(typeof users.value)[number] | undefined>(props.showProfile ? users.value[0] : undefined)
const action = computed(() => selected.value?.active ? '停用' : '启用')

async function toggleAccount() {
  if (!selected.value) return
  selected.value.active = !selected.value.active
  const lastOnPage = items.value.length === 1 && status.value !== 'all'
  await load(lastOnPage ? Math.max(1, page.value - 1) : page.value)
}
</script>

<template>
  <ERecordProfile v-if="profile" :title="profile.name" back-label="返回用户列表" @back="profile = undefined">
    <template #meta>
      <EBadge variant="outline">{{ profile.role }}</EBadge>
      <EStatusBadge :tone="profile.active ? 'active' : 'stopped'" :label="profile.active ? '已启用' : '已停用'" />
    </template>
    <template #description>用户编号 {{ profile.id }}</template>
    <template #actions>
      <EButton size="sm" variant="outline" @click="selected = profile">{{ profile.active ? '停用账户' : '启用账户' }}</EButton>
    </template>
  </ERecordProfile>
  <EPageTable v-else class="h-full" :columns="columns" :data="items" :filtered="Boolean(query) || status !== 'all'"
    :page="page" :page-size="pageSize" :total="total" :loading="loading"
    @update:page="load" @update:page-size="setPageSize">
    <template #toolbar>
      <EListToolbar v-model="keyword" v-model:filter="status" :options="options" filter-label="账户状态"
        placeholder="按姓名查询" :maxlength="32" :loading="loading" @search="load(1, keyword)" />
    </template>
    <template #cell-name="{ row }">
      <EButton variant="link" size="sm" class="h-auto px-0" @click="profile = row">{{ row.name }}</EButton>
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
    @confirm="toggleAccount"
    @update:open="selected = undefined"
  />
</template>
