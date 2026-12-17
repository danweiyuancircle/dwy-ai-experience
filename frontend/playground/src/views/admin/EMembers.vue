<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { useRouter } from 'vue-router'
import { Plus, Upload } from 'lucide-vue-next'
import type { TableColumn } from '@dwydev/eui'
import {
  EActivityLog, EAdvancedFilter, EBatchActionBar, EColumnSettings, EPageTable,
  EWorkspaceSwitcher, type FilterRule,
} from '@dwydev/eui/admin/components'
import { active, record, workspace, workspaces, type Member } from './members'

const router = useRouter()
const columns: TableColumn[] = [
  { key: 'name', title: '姓名', width: 120 },
  { key: 'email', title: '邮箱', width: 220 },
  { key: 'department', title: '部门', width: 130 },
  { key: 'status', title: '状态', width: 110 },
]
const fields = columns.map(c => ({ key: c.key, label: c.title }))
const visible = ref(columns.slice())
const selected = ref<(string | number)[]>([])
const keyword = ref('')
const rules = ref<FilterRule[]>([])
const presets = ref<{ label: string; rules: FilterRule[] }[]>([])
const page = ref(1)
const pageSize = ref(10)
const filtered = computed(() => active.value.members.filter(member => {
  const search = keyword.value.trim().toLowerCase()
  return [member.name, member.email].some(value => value.toLowerCase().includes(search)) &&
    rules.value.every(rule => {
      const value = member[rule.field as keyof Member]
      if (rule.operator === 'contains') return value.includes(rule.value)
      return rule.operator === 'eq' ? value === rule.value : value !== rule.value
    })
}))
const rows = computed(() => filtered.value.slice((page.value - 1) * pageSize.value, page.value * pageSize.value))
const editing = ref(false)
const disabling = ref(false)
const adding = ref(false)
const department = ref('')
const name = ref('')
const email = ref('')
const address = computed(() => email.value.trim().toLowerCase())
const duplicate = computed(() => active.value.members.some(m => m.email === address.value))
const valid = computed(() => name.value.trim() && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(address.value) && !duplicate.value)

watch(workspace, () => {
  keyword.value = ''
  rules.value = []
  presets.value = []
  editing.value = disabling.value = adding.value = false
  name.value = email.value = department.value = ''
})
watch([keyword, rules, pageSize], () => page.value = 1)
watch(rows, () => selected.value = [])

function change(field: 'status' | 'department', value: string) {
  for (const member of rows.value) {
    if (!selected.value.includes(member.email) || member[field] === value) continue
    const before = member[field]
    member[field] = value
    record('修改' + member.name + '的' + (field === 'status' ? '状态' : '部门'), before, value)
  }
  selected.value = []
  editing.value = disabling.value = false
  department.value = ''
  page.value = 1
}

function create() {
  if (!valid.value) return
  active.value.members.unshift({ name: name.value.trim(), email: address.value, status: '正常', department: '未分配' })
  record('新建成员 ' + name.value.trim())
  name.value = email.value = keyword.value = ''
  rules.value = []
  adding.value = false
}
</script>
<template>
  <div class="min-w-0 space-y-4">
    <div class="flex flex-wrap items-center gap-2">
      <EWorkspaceSwitcher v-model="workspace" class="mr-auto" :options="workspaces" />
      <EButton variant="outline" @click="router.push('/admin/ops/import')"><Upload />导入用户</EButton>
      <EButton @click="adding = true"><Plus />新建用户</EButton>
    </div>
    <div class="flex items-center gap-2">
      <EInput v-model="keyword" class="mr-auto max-w-sm" placeholder="搜索姓名或邮箱" aria-label="搜索姓名或邮箱" />
      <EColumnSettings v-model="visible" :columns="columns" />
    </div>
    <EAdvancedFilter :key="workspace" v-model="rules" :fields="fields" :presets="presets"
      @save="presets.push({ label: '方案 ' + (presets.length + 1), rules: $event })" />
    <EBatchActionBar v-model="selected">
      <EButton size="sm" variant="outline" @click="editing = true">批量调整部门</EButton>
      <EButton size="sm" variant="outline" @click="disabling = true">停用</EButton>
    </EBatchActionBar>
    <EPageTable v-model:page="page" v-model:page-size="pageSize" v-model:selected-keys="selected"
      row-key="email" selectable :columns="visible" :data="rows" :total="filtered.length" :fill="false" />
    <ETypography variant="h3">操作记录</ETypography>
    <EActivityLog v-if="active.log.length" :items="active.log" />
    <ETypography v-else variant="muted">当前空间暂无操作记录</ETypography>
    <EFormDialog v-model:open="editing" title="批量调整部门" :confirm-disabled="!department.trim()" @confirm="change('department', department.trim())">
      <EInput v-model="department" placeholder="新部门" aria-label="新部门" />
    </EFormDialog>
    <EConfirmDialog v-model:open="disabling" title="停用成员" :message="'确认停用选中的 ' + selected.length + ' 名成员？'" confirm-text="停用" @confirm="change('status', '已停用')" />
    <EFormDialog v-model:open="adding" title="新建用户" :confirm-disabled="!valid" @confirm="create">
      <EInput v-model="name" placeholder="姓名" aria-label="姓名" />
      <EInput v-model="email" class="mt-3" placeholder="邮箱" aria-label="邮箱" />
      <ETypography v-if="duplicate" variant="muted">邮箱已存在</ETypography>
    </EFormDialog>
  </div>
</template>
