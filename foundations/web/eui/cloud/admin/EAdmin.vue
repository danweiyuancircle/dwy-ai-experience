<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { ArrowLeft, Plus } from 'lucide-vue-next'
import { EBadge, EButton, EFormDialog, EInput, ELabel, EPageHeader, useMessageBox, type DropdownMenuItem } from '../../src/core'
import { EListToolbar, EPageTable, ERecordActions, ERecordPreview, EStatusBadge } from '../../src/admin/blocks'
import { adminDetail, tables } from './menu'
import EAdminDetail from './EAdminDetail.vue'
import EOverview from './EOverview.vue'
import EManagement from './EManagement.vue'
import ETrafficPacks from './ETrafficPacks.vue'

/** 与侧栏共用路由标题，演示数据仅在当前后台实例内有效。 */
const props = defineProps<{ path: string; title: string }>()
type Row = Record<string, string>
const data = ref(structuredClone(tables))
const box = useMessageBox()
const path = computed(() => {
  if (props.path === '/admin/overview') return '/admin'
  if (props.path.startsWith('/admin/active-users/')) return '/admin/active-users'
  if (props.path === '/admin/factor-groups/catalog') return '/admin/factor-catalog'
  return props.path
})
const detail = computed(() => adminDetail(path.value, data.value))
const selected = ref<Row>()
const draft = ref<Row>()
const editing = ref<Row>()
const editors: Record<string, { label: string; fields: Row }> = {
  '/admin/tutorials': { label: '教程', fields: { name: '标题', link: '链接', category: '分类' } },
  '/admin/factor-groups': { label: '分组', fields: { name: '分组名称', summary: '简介', time: '每日最早开放时间', price: '月付' } },
}
const editor = computed(() => editors[path.value])
const search = ref('')
const status = ref('')
const metric = ref('out')
const traffic = computed(() => path.value === '/admin/traffic')
const filter = computed({
  get: () => traffic.value ? metric.value : status.value,
  set(value: string) {
    if (traffic.value) metric.value = value
    else status.value = value
  },
})
const page = ref(1)
const size = ref(10)
const sort = ref<{ key: string; order: 'asc' | 'desc' | null }>({ key: '', order: null })
const table = computed(() => data.value[traffic.value && metric.value === 'quota' ? '/admin/active-users' : path.value])
const filters = computed(() => {
  if (traffic.value) return [{ label: '出站流量', value: 'out' }, { label: '配额用量', value: 'quota' }]
  const values = [...new Set(table.value.rows.map(row => row.status).filter(Boolean))]
  if (values.length) return [{ value: '', label: '全部状态' }, ...values.map(value => ({ value, label: value }))]
})
const rows = computed(() => {
  const term = search.value.trim().toLowerCase()
  const result = table.value.rows.filter(row => (!status.value || row.status === status.value)
    && table.value.columns.some(({ key }) => row[key].toLowerCase().includes(term)))
  const { key, order } = sort.value
  if (order) result.sort((a, b) => a[key].localeCompare(b[key], 'zh-CN', { numeric: true }) * (order === 'asc' ? 1 : -1))
  return result
})
const columns = computed(() => [
  ...table.value.columns.map(({ key, label }) => ({ key, title: label, sortable: ['name', 'created', 'requests', 'failed', 'date', 'count', 'subscribers', 'trials'].includes(key) })),
  { key: 'actions', title: '操作', width: path.value === '/admin/factor-groups' ? 180 : 112 },
])
const fields = computed(() => {
  const row = selected.value
  if (!row) return []
  const labels = { ...Object.fromEntries(table.value.columns.map(c => [c.key, c.label])), ...editor.value?.fields }
  return Object.entries(labels).filter(([key]) => row[key]).map(([key, label]) => ({ label, value: row[key] }))
})

function firstPage() {
  page.value = 1
}
watch([search, status, size, metric, sort], firstPage)
watch(path, () => {
  selected.value = draft.value = editing.value = undefined
})
// 从档案返回来源列表时保留已选筛选、排序与页码。
watch(() => path.value.split('/')[2], () => {
  search.value = status.value = ''
  metric.value = 'out'
  sort.value = { key: '', order: null }
})
function edit(row?: Row) {
  editing.value = row
  draft.value = { ...row }
}
function save() {
  if (!draft.value) return
  const entry = draft.value
  if (path.value === '/admin/tutorials') {
    entry.date = new Date().toLocaleDateString('sv-SE')
    if (!editing.value) entry.status = '草稿'
  } else if (!editing.value) {
    entry.id = String(Math.max(...table.value.rows.map(row => Number(row.id)), 0) + 1)
    entry.count = '0'
  }
  if (editing.value) Object.assign(editing.value, entry)
  else table.value.rows.unshift(entry)
  draft.value = undefined
  search.value = status.value = ''
  firstPage()
}
function moreActions(row: Row): DropdownMenuItem[] {
  if (path.value === '/admin/users') {
    const url = '#/admin/users/' + row.id
    const toggle = row.status === '正常' ? '禁用' : '启用'
    return [
      { key: 'profile', label: '售后明细', href: url },
      { key: 'usage', label: '流量明细', href: url + '/usage' },
      { key: toggle, label: toggle, divided: true, variant: toggle === '禁用' ? 'destructive' : 'default' },
    ]
  }
  if (path.value === '/admin/tutorials') {
    const publish = row.status === '已发布' ? '撤回' : '发布'
    return [
      { key: 'edit', label: '编辑' },
      { key: publish, label: publish },
      { key: '删除', label: '删除', divided: true, variant: 'destructive' },
    ]
  }
  return []
}

function selectAction(row: Row, key: string) {
  if (key === 'edit') return edit(row)
  if (key !== 'profile' && key !== 'usage') void change(row, key)
}

async function change(row: Row, action: string) {
  const source = table.value
  if (await box.confirm('仅更改当前预览中的「' + row.name + '」。', action + '确认', {
    confirmText: action, type: action === '删除' || action === '禁用' ? 'error' : 'info',
  }) !== 'confirm') return
  if (source !== table.value) return
  if (action === '删除') source.rows.splice(source.rows.indexOf(row), 1)
  if (action === '清理') row.count = '0'
  if (action === '禁用' || action === '启用') row.status = action === '启用' ? '正常' : '已禁用'
  if (action === '发布' || action === '撤回') row.status = action === '发布' ? '已发布' : '草稿'
  if (status.value && !source.rows.some(r => r.status === status.value)) status.value = ''
  if (page.value > 1 && rows.value.length <= (page.value - 1) * size.value) page.value--
}
const description = computed(() => {
  if (path.value === '/admin/invoices') return '暂不提供开票申请，仅保留历史记录。'
  if (path.value === '/admin/caches') return '只清清单里的缓存，下次查询会回源。登录、账本、限流不在清单里。'
  if (path.value === '/admin/active-users') return props.path.split('/')[3] ?? '今日活跃用户'
  if (path.value === '/admin/factor-operations') return '人数按当前有效权益统计，销售额按已开通的实付订单累计。'
  return undefined
})
</script>

<template>
  <div class="min-w-0 space-y-5">
    <EPageHeader :title="title" :description="description">
      <EButton v-if="detail && title === '流量明细'" as-child variant="outline"><a :href="'#' + path.slice(0, -6)"><ArrowLeft />返回售后明细</a></EButton>
      <EButton v-else-if="detail && title === '售后明细'" as-child variant="outline"><a href="#/admin/users"><ArrowLeft />返回用户列表</a></EButton>
      <EButton v-else-if="path === '/admin/factor-groups'" as-child variant="outline"><a href="#/admin/factor-catalog">维护因子目录</a></EButton>
      <EButton v-else-if="path === '/admin/factor-catalog' || detail" as-child variant="outline"><a href="#/admin/factor-groups"><ArrowLeft />分组列表</a></EButton>
      <EButton v-else-if="path === '/admin/active-users'" as-child variant="outline"><a href="#/admin"><ArrowLeft />返回概览</a></EButton>
      <EBadge variant="secondary">示例数据</EBadge>
    </EPageHeader>
    <EOverview v-if="path === '/admin'" />
    <EAdminDetail v-else-if="detail" :key="path" :title="title" :row="detail.row" />
    <ETrafficPacks v-else-if="path === '/admin/traffic-packs'" />
    <EManagement v-else-if="path === '/admin/announcements' || path === '/admin/system-config'"
      :key="path" :section="path === '/admin/announcements' ? 'announcements' : 'system-config'" />
    <template v-else-if="table">
      <EPageTable :key="path" v-model:page="page" v-model:page-size="size" :page-sizes="[5,10,20]"
        :fill="false" :columns :total="rows.length" :data="rows.slice((page-1)*size, page*size)" mobile-layout="stack"
        :sort-state="sort" @sort="(key, order) => sort = { key, order }" @row-click="row => selected = row">
        <template #toolbar>
          <EListToolbar v-model="search" v-model:filter="filter" :options="filters" :maxlength="100"
            :placeholder="traffic ? '搜索用户名或邮箱' : '搜索' + title" :filter-label="traffic ? '统计口径' : '状态'" @search="firstPage" />
        </template>
        <template v-if="editor" #actions>
          <EButton @click="edit()"><Plus />新建{{ editor.label }}</EButton>
        </template>
        <template #cell-status="{ value }">
          <EStatusBadge :tone="['已支付','正常','已发布','已开票'].includes(value) ? 'active' : 'neutral'" :label="value" />
        </template>
        <template #cell-actions="{ row }">
          <ERecordActions v-slot="{ button }" :items="moreActions(row)" :aria-label="'更多操作 ' + row.name"
            @select="selectAction(row, $event)">
            <EButton v-bind="button" @click="selected = row">查看</EButton>
            <template v-if="path === '/admin/factor-groups'">
              <EButton v-bind="button" @click="edit(row)">编辑</EButton>
              <EButton v-bind="button" as-child><a :href="'#/admin/factor-groups/' + row.id">分配因子</a></EButton>
            </template>
            <EButton v-if="path === '/admin/caches' && row.count !== '0'" v-bind="button" @click="change(row, '清理')">清理</EButton>
          </ERecordActions>
        </template>
      </EPageTable>
      <ERecordPreview v-if="selected" :open="true" :title="title + ' · 详情'" :fields @update:open="selected = undefined" />
      <EFormDialog v-if="draft && editor" :open="true" :title="(editing ? '编辑' : '新建') + editor.label" form="admin-editor"
        description="仅更改本地示例数据。" confirm-text="保存" @update:open="draft = undefined">
        <form id="admin-editor" class="grid gap-4" @submit.prevent="save">
          <div v-for="(label, key) in editor.fields" :key="key" class="grid gap-2">
            <ELabel :for="'draft-' + key">{{ label }}</ELabel>
            <EInput :id="'draft-' + key" v-model="draft[key]" required pattern=".*\S.*" :type="key === 'link' ? 'url' : key === 'time' ? 'time' : 'text'" />
          </div>
        </form>
      </EFormDialog>
    </template>
  </div>
</template>
