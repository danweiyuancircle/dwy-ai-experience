<script setup lang="ts">
import { computed, ref, useId, watch } from 'vue'
import { Plus } from 'lucide-vue-next'
import {
  EBadge, EButton, ECheckbox, EDatePicker, EForm, EFormDialog, EFormItem, EInput, ENumberField,
  ESelect, ESwitch, useMessage, useMessageBox, type DropdownMenuItem,
} from '../../src/core'
import { EListToolbar, EPageTable, ERecordActions, ERecordPreview, EStatusBadge } from '../../src/admin/blocks'
import { initialPacks, matchingPacks, saleFen, savePack, type PackPromotion, type TrafficPack } from './traffic-packs'

const packs = ref(initialPacks())
const promo = ref<PackPromotion>({ enabled: false, discount: 8, start: '', end: '' })
const promoDraft = ref({ ...promo.value })
const message = useMessage()
const box = useMessageBox()
const formId = useId()
const draft = ref<TrafficPack>()
const preview = ref<TrafficPack>()
const editing = ref(false)
const showing = ref(false)
const pricing = ref(false)
const search = ref('')
const query = ref('')
const status = ref('all')
const page = ref(1)
const size = ref(10)
const filters = [{ value: 'all', label: '全部状态' }, { value: 'active', label: '已上架' }, { value: 'inactive', label: '已下架' }]
const columns = [
  { key: 'name', title: '流量包' }, { key: 'size', title: '流量' }, { key: 'price', title: '售价' },
  { key: 'discount', title: '优惠' }, { key: 'active', title: '状态' }, { key: 'actions', title: '操作' },
]
const filtered = computed(() => matchingPacks(packs.value, query.value, status.value))
watch([query, status, size], () => { page.value = 1 })
watch(() => filtered.value.length, count => { page.value = Math.min(page.value, Math.max(1, Math.ceil(count / size.value))) })
const original = computed(() => packs.value.find(row => row.id === draft.value?.id))
const mode = ref('follow')
const modes = [{ value: 'follow', label: '跟随全场' }, { value: 'custom', label: '单独打折' }, { value: 'none', label: '不打折' }]

function price(row: TrafficPack) {
  const today = new Date().toLocaleDateString('sv-SE', { timeZone: 'Asia/Shanghai' })
  return '¥ ' + (saleFen(row, promo.value, today) / 100).toFixed(2)
}
function discount(row: TrafficPack) {
  if (!row.discount) return '跟随全场'
  return row.discount === 10 ? '不打折' : row.discount + ' 折'
}
const fields = computed(() => {
  const row = preview.value
  if (!row) return []
  return [
    { label: '流量', value: row.size + ' GB' }, { label: '标价', value: '¥ ' + row.price.toFixed(2) },
    { label: '售价', value: price(row) }, { label: '优惠', value: discount(row) },
    { label: '排序', value: row.sort }, { label: '常买', value: row.featured ? '是' : '否' },
    { label: '状态', value: row.active ? '已上架' : '已下架' },
  ]
})
function view(row: TrafficPack) {
  preview.value = row
  showing.value = true
}
function edit(row?: TrafficPack) {
  showing.value = false
  draft.value = row ? { ...row } : {
    id: Math.max(0, ...packs.value.map(item => item.id)) + 1, name: '', size: 10, price: 19,
    sort: 0, active: true, featured: false, discount: 0,
  }
  mode.value = !draft.value.discount ? 'follow' : draft.value.discount === 10 ? 'none' : 'custom'
  if (mode.value !== 'custom') draft.value.discount = 8
  editing.value = true
}
async function save() {
  if (!draft.value) return
  const next = { ...draft.value }
  if (mode.value !== 'custom') next.discount = mode.value === 'none' ? 10 : 0
  const rows = packs.value.map(row => ({ ...row }))
  const error = savePack(rows, next)
  if (error) return message.error(error)
  const prior = packs.value.find(row => row.featured && row.id !== next.id)
  if (next.featured && prior && await box.confirm(`将替换「${prior.name}」的常买标记。`, '设为常买？') !== 'confirm') return
  if (original.value?.active && !next.active && await box.confirm('下架后将从定价页隐藏。', '确认下架？') !== 'confirm') return
  packs.value = rows
  editing.value = false
  message.success('已保存到本地预览')
}
function actions(row: TrafficPack): DropdownMenuItem[] {
  return [
    { key: 'edit', label: '编辑' }, { key: 'toggle', label: row.active ? '下架' : '上架' },
    { key: 'delete', label: '删除', divided: true, variant: 'destructive' },
  ]
}
async function select(row: TrafficPack, key: string) {
  if (key === 'edit') return edit(row)
  if (key === 'delete') {
    if (await box.confirm(`删除「${row.name}」后将从演示列表移除。`, '删除流量包', { type: 'error', confirmText: '删除' }) !== 'confirm') return
    packs.value = packs.value.filter(item => item.id !== row.id)
  } else if (key === 'toggle') {
    if (row.active && await box.confirm(`「${row.name}」将从定价页隐藏。`, '下架流量包', { confirmText: '下架' }) !== 'confirm') return
    row.active = !row.active
  }
}
function savePromo() {
  const { start, end } = promoDraft.value
  if (start && end && start > end) return message.error('结束日期不能早于开始日期')
  promo.value = { ...promoDraft.value }
  pricing.value = false
  message.success('已更新演示优惠')
}
</script>

<template>
  <div class="flex flex-wrap items-center gap-3 text-sm">
    <ESwitch v-model="promo.enabled" label="启用优惠" />
    <span class="text-muted-foreground">全场 {{ promo.discount === 10 ? '不打折' : promo.discount + ' 折' }} · {{ promo.start || '立即开始' }} 至 {{ promo.end || '长期' }}</span>
    <EButton size="sm" variant="outline" @click="promoDraft = { ...promo }; pricing = true">设置优惠</EButton>
  </div>
  <EPageTable v-model:page="page" v-model:page-size="size" :page-sizes="[10, 20, 50]" :fill="false" mobile-layout="stack" :columns="columns"
    :total="filtered.length" :data="filtered.slice((page - 1) * size, page * size)" @row-click="view">
    <template #toolbar>
      <EListToolbar v-model="search" v-model:filter="status" filter-label="上架状态" placeholder="流量包名称"
        :maxlength="50" :options="filters" @search="query = search" />
    </template>
    <template #actions><EButton @click="edit()"><Plus />新增流量包</EButton></template>
    <template #cell-name="{ row }">
      <span class="break-all whitespace-normal">{{ row.name }}</span>
      <EBadge v-if="row.featured" class="ml-2" variant="secondary">常买</EBadge>
    </template>
    <template #cell-size="{ value }">{{ value }} GB</template>
    <template #cell-price="{ row }">{{ price(row) }}</template>
    <template #cell-discount="{ row }">{{ discount(row) }}</template>
    <template #cell-active="{ value }"><EStatusBadge :tone="value ? 'active' : 'neutral'" :label="value ? '已上架' : '已下架'" /></template>
    <template #cell-actions="{ row }">
      <ERecordActions v-slot="{ button }" :items="actions(row)" :aria-label="'更多操作 ' + row.name" @select="select(row, $event)">
        <EButton v-bind="button" @click="view(row)">查看</EButton>
      </ERecordActions>
    </template>
  </EPageTable>
  <ERecordPreview v-if="preview" v-model:open="showing" :title="preview.name" :fields="fields">
    <template #actions><EButton @click="edit(preview)">编辑</EButton></template>
  </ERecordPreview>
  <EFormDialog v-if="draft" v-model:open="editing" :title="original ? '编辑流量包' : '新增流量包'" :form="formId" confirm-text="保存">
    <EForm :id="formId" :model="draft" label-position="top" class="grid gap-4 sm:grid-cols-2" @submit="save">
      <EFormItem class="sm:col-span-2" label="流量包名称" prop="name" required><EInput v-model="draft.name" :maxlength="50" required /></EFormItem>
      <EFormItem label="流量（GB）" prop="size" required><ENumberField v-model="draft.size" :min="0.01" :max="1024" :step="0.01" required /></EFormItem>
      <EFormItem label="标价（元）" prop="price" required><ENumberField v-model="draft.price" :min="0.01" :max="1000000" :step="0.01" required /></EFormItem>
      <EFormItem label="排序" prop="sort"><ENumberField v-model="draft.sort" :min="0" :max="10000" :step="1" required /></EFormItem>
      <EFormItem label="优惠方式" prop="mode"><ESelect v-model="mode" :options="modes" class="w-full" /></EFormItem>
      <EFormItem v-if="mode === 'custom'" label="折数" prop="discount"><ENumberField v-model="draft.discount" :min="1" :max="9.99" :step="0.01" required /></EFormItem>
      <div class="flex flex-wrap gap-4 sm:col-span-2">
        <ECheckbox v-model="draft.featured" label="设为常买" /><ECheckbox v-model="draft.active" label="上架" />
      </div>
    </EForm>
  </EFormDialog>
  <EFormDialog v-model:open="pricing" title="全场优惠" :form="formId + '-promo'" confirm-text="保存"
    description="10 折表示原价。日期留空不限，截止日当天仍享优惠。">
    <EForm :id="formId + '-promo'" :model="promoDraft" label-position="top" class="grid gap-4" @submit="savePromo">
      <ESwitch v-model="promoDraft.enabled" label="启用优惠" />
      <EFormItem label="全场折数" prop="discount"><ENumberField v-model="promoDraft.discount" :min="1" :max="10" :step="0.01" required /></EFormItem>
      <EFormItem label="开始日期" prop="start"><EDatePicker v-model="promoDraft.start" aria-label="开始日期" /></EFormItem>
      <EFormItem label="结束日期" prop="end"><EDatePicker v-model="promoDraft.end" aria-label="结束日期" /></EFormItem>
    </EForm>
  </EFormDialog>
</template>
