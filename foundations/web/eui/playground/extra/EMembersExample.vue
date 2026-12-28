<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { EButton, ETable, type TableColumn } from '../../src'
import { EAdvancedFilter, EBatchActionBar, EColumnSettings, type FilterRule } from '../../src/admin/components'

const columns: TableColumn[] = [
  { key: 'name', title: '姓名' }, { key: 'team', title: '团队' }, { key: 'status', title: '审核状态' },
]
const fields = columns.map(column => ({ key: column.key, label: column.title }))
const visible = ref(columns.slice())
const selected = ref<(number | string)[]>([])
const rules = ref<FilterRule[]>([])
const members = ref([
  { id: 'A1', name: '林晓', team: '产品', status: '已通过' },
  { id: 'A2', name: '陈亦凡', team: '设计', status: '待审核' },
  { id: 'A3', name: '谢宁', team: '产品', status: '待审核' },
  { id: 'A4', name: '徐清', team: '研发', status: '已通过' },
])
const filtered = computed(() => members.value.filter(member => rules.value.every(rule => {
  const text = member[rule.field as keyof typeof member]
  if (rule.operator === 'contains') return text.includes(rule.value)
  return rule.operator === 'eq' ? text === rule.value : text !== rule.value
})))
watch(rules, () => { selected.value = [] })

function review(status: string) {
  for (const member of filtered.value) {
    if (selected.value.includes(member.id)) member.status = status
  }
  selected.value = []
}
</script>

<template>
  <div class="grid min-w-0 gap-3">
    <div class="flex flex-wrap items-start justify-between gap-2">
      <EAdvancedFilter v-model="rules" :fields="fields" class="min-w-0 flex-1" />
      <EColumnSettings v-model="visible" :columns="columns" />
    </div>
    <EBatchActionBar v-model="selected">
      <EButton size="sm" @click="review('已通过')">通过审核</EButton>
      <EButton size="sm" variant="outline" @click="review('待审核')">重新审核</EButton>
    </EBatchActionBar>
    <ETable v-model:selected-keys="selected" selectable :columns="visible" :data="filtered" mobile-layout="stack"
      :row-selection-label="member => '选择' + member.name" empty-text="没有匹配的成员，请调整筛选条件" />
  </div>
</template>
