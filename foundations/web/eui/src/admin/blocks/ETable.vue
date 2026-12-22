<script setup lang="ts" generic="Row extends Record<string, any>">
import { useBlueLocale } from '../../core/locale'
import { computed, ref, useId, useAttrs, h } from 'vue'
import { ArrowDown, ArrowUp, ArrowUpDown, ChevronRight } from 'lucide-vue-next'
import ERecordEllipsis from './ERecordEllipsis.vue'
import { ESpinner } from '../../core/index'
import { Checkbox as ECheckbox } from '../../ui/checkbox'
import { Table, TableBody, TableHeader, TableHead, TableRow, TableCell, TableEmpty } from '../../ui/table'
import type { TableColumn } from '../../types'

type Key = string | number
/** 受控数据表。选择和展开依赖唯一 rowKey，排序只通知调用方。 */
const props = withDefaults(defineProps<{
  columns?: TableColumn[]
  data?: readonly Row[]
  rowKey?: string
  /** 服务端排序由列表保存，传入时表头只反映已应用的排序。 */
  sortState?: { key: string; order: 'asc' | 'desc' | null }
  loading?: boolean
  rowClassName?: string | ((row: Row, index: number) => string)
  selectedKeys?: Key[]
  expandedRowKeys?: Key[]
  expandable?: boolean
  selectable?: boolean
  selectionDisabled?: boolean
  selectAllLabel?: string
  rowSelectionLabel?: (row: Row) => string
  emptyText?: string
  /** stack 在窄屏逐行展示字段名与值，并保留全选和可排序列。 */
  mobileLayout?: 'scroll' | 'stack'
  onRowClick?: (row: Row, index: number) => void
}>(), { columns: () => [], data: () => [], rowKey: 'id', selectedKeys: () => [], expandedRowKeys: () => [] })
const emit = defineEmits<{
  sort: [key: string, order: 'asc' | 'desc' | null]
  'row-click': [row: Row, index: number]
  'update:selectedKeys': [keys: Key[]]
  'update:expandedRowKeys': [keys: Key[]]
}>()
const attrs = useAttrs()
const fixedLayout = () => String(attrs.class ?? '').split(/\s+/).includes('table-fixed')
const localSort = ref<{ key: string; order: 'asc' | 'desc' | null }>({ key: '', order: null })
const sorting = computed(() => props.sortState ?? localSort.value)
const id = useId()
const keys = computed<Key[]>(() => props.data.map((row, i) => row[props.rowKey] ?? i))
const checked = computed(() => new Set(props.selectedKeys))
const current = computed(() => keys.value.filter(key => checked.value.has(key)))
const count = computed(() => props.columns.length + Number(props.selectable) + Number(props.expandable))
function sort(key: string) {
  const current = sorting.value
  const order = key !== current.key || !current.order ? 'asc' : current.order === 'asc' ? 'desc' : null
  if (!props.sortState) localSort.value = { key, order }
  emit('sort', key, order)
}
function select(targets: Key[], value: boolean) {
  const next = new Set(checked.value)
  for (const key of targets) value ? next.add(key) : next.delete(key)
  emit('update:selectedKeys', [...next])
}
function expand(key: Key) {
  const values = props.expandedRowKeys
  emit('update:expandedRowKeys', values.includes(key) ? values.filter(k => k !== key) : [...values, key])
}
function activate(e: Event, index: number) {
  if (props.loading || (e.target as Element).closest('a,button,input,textarea,select,label,[role=button],[role=checkbox]')) return
  emit('row-click', props.data[index], index)
}
function style(col: TableColumn) {
  return { width: typeof col.width === 'number' ? col.width + 'px' : col.width,
    minWidth: col.minWidth ? col.minWidth + 'px' : undefined, textAlign: col.align }
}
const renderValue = ({ col, row, index }: { col: TableColumn; row: Row; index: number }) =>
  h('span', col.render!(row, index))
const { t } = useBlueLocale()
</script>

<template>
  <div class="relative flex min-h-0 min-w-0 flex-col" :aria-busy="loading">
    <Table :class="[fixedLayout() && 'table-fixed', mobileLayout === 'stack' && 'max-sm:block max-sm:[&_thead]:block max-sm:[&_thead_tr]:flex max-sm:[&_thead_tr]:flex-wrap max-sm:[&_th]:flex max-sm:[&_th]:items-center max-sm:[&_th]:w-auto! max-sm:[&_th]:min-w-0! max-sm:[&_tbody]:block max-sm:[&_tbody_tr]:block max-sm:[&_td]:flex max-sm:[&_td]:justify-between max-sm:[&_td]:gap-3 max-sm:[&_td]:whitespace-normal']">
      <TableHeader class="sticky top-0 z-10 bg-muted">
        <TableRow>
          <TableHead v-if="selectable" :style="{ width: selectAllLabel ? undefined : '48px' }">
            <label class="flex items-center gap-1 max-sm:min-h-10">
              <ECheckbox :aria-label="selectAllLabel ?? (keys.length && current.length === keys.length ? t('取消全选当前页', 'Deselect all on this page') : t('全选当前页', 'Select all on this page'))" :disabled="selectionDisabled || loading || !keys.length"
                :model-value="current.length === 0 ? false : current.length === keys.length ? true : 'indeterminate'"
                @update:model-value="select(keys, $event === true)" />
              {{ selectAllLabel }}
              <span v-if="!selectAllLabel && mobileLayout === 'stack'" class="sm:hidden">{{ t('全选', 'Select all') }}</span>
            </label>
          </TableHead>
          <TableHead v-if="expandable" class="w-10" :class="mobileLayout === 'stack' && 'max-sm:sr-only'"><span class="sr-only">{{ t('展开', 'Expand') }}</span></TableHead>
          <TableHead v-for="col in columns" :key="col.key" :style="style(col)"
            :class="mobileLayout === 'stack' && !col.sortable && 'max-sm:sr-only'"
            :aria-sort="sorting.key === col.key && sorting.order ? sorting.order === 'asc' ? 'ascending' : 'descending' : undefined">
            <button v-if="col.sortable" class="inline-flex items-center gap-1 max-sm:min-h-10" type="button" @click="sort(col.key)">
              {{ col.title }}<component :is="sorting.key !== col.key || !sorting.order ? ArrowUpDown : sorting.order === 'asc' ? ArrowUp : ArrowDown" class="size-3.5" />
            </button>
            <template v-else>{{ col.title }}</template>
          </TableHead>
        </TableRow>
      </TableHeader>
      <TableBody>
        <TableEmpty v-if="!data.length && !loading" :colspan="count"><slot name="empty">{{ emptyText ?? t('暂无数据', 'No data') }}</slot></TableEmpty>
        <template v-for="(row, index) in data" :key="keys[index]">
          <TableRow :class="['data-[state=selected]:bg-primary/10', typeof rowClassName === 'function' ? rowClassName(row, index) : rowClassName]"
            :tabindex="onRowClick ? 0 : undefined" :data-state="checked.has(keys[index]) ? 'selected' : undefined"
            @click="activate($event, index)" @keydown.enter.self="activate($event, index)">
            <TableCell v-if="selectable">
              <ECheckbox class="relative max-sm:after:absolute max-sm:after:-inset-3" :model-value="checked.has(keys[index])" :disabled="selectionDisabled || loading"
                :aria-label="rowSelectionLabel?.(row) ?? t('选择行 ', 'Select row ') + keys[index]" @update:model-value="select([keys[index]], $event === true)" />
            </TableCell>
            <TableCell v-if="expandable">
              <button type="button" class="grid size-7 place-items-center" :aria-controls="id + index"
                :aria-expanded="expandedRowKeys.includes(keys[index])" :aria-label="t('展开行详情', 'Expand row details')" @click="expand(keys[index])">
                <ChevronRight class="size-4" :class="expandedRowKeys.includes(keys[index]) && 'rotate-90'" />
              </button>
            </TableCell>
            <TableCell v-for="col in columns" :key="col.key" :style="style(col)" :class="['whitespace-normal [overflow-wrap:anywhere]', mobileLayout === 'stack' && 'max-sm:w-full! max-sm:min-w-0!', col.fixed && 'sticky bg-background', col.fixed === 'left' ? 'left-0' : col.fixed === 'right' && 'right-0']">
              <span v-if="mobileLayout === 'stack'" class="shrink-0 text-muted-foreground sm:hidden">{{ col.title }}</span>
              <slot :name="'cell-' + col.key" :row="row" :value="row[col.key]" :index="index">
                <renderValue v-if="col.render" :col="col" :row="row" :index="index" />
                <ERecordEllipsis v-else-if="typeof row[col.key] === 'string' && row[col.key]"
                  :text="row[col.key]" :class="fixedLayout() ? 'max-w-full' : 'max-w-xs'" tooltip-class="max-w-[min(32rem,85vw)] text-wrap [overflow-wrap:anywhere]" />
                <template v-else>{{ row[col.key] }}</template>
              </slot>
            </TableCell>
          </TableRow>
          <TableRow v-if="expandable && expandedRowKeys.includes(keys[index])" :id="id + index">
            <TableCell :colspan="count" class="whitespace-normal"><slot name="expand" :row="row" :index="index" /></TableCell>
          </TableRow>
        </template>
      </TableBody>
    </Table>
    <div v-if="loading" class="absolute inset-0 z-20 grid min-h-10 place-items-center bg-background/60"><ESpinner /></div>
  </div>
</template>
