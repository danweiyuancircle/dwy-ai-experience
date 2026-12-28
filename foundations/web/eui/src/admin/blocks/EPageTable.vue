<script setup lang="ts" generic="Row extends Record<string, any>">
import { useBlueLocale } from '../../core/locale'
import { computed, ref, useSlots, watch, type HTMLAttributes, type Slots } from 'vue'
import { EEmpty, ESpinner } from '../../core/index'
import ETable from './ETable.vue'
import EPagination from './EPagination.vue'
import { DEFAULT_LIST_PAGE_SIZE, LIST_PAGE_SIZES } from '../components/paged-table/pageSizes'

defineOptions({ inheritAttrs: false, components: { ESpinner, EEmpty } })
/** 当前页数据由调用方传入。total 缺省时省略分页，表格属性及事件直接透传。 */
const props = withDefaults(defineProps<{
  class?: HTMLAttributes['class']
  style?: HTMLAttributes['style']
  data?: readonly Row[]
  page?: number
  pageSize?: number
  total?: number
  pageSizes?: number[]
  hideWhenEmpty?: boolean
  showTotal?: boolean
  fill?: boolean
  filtered?: boolean
  loading?: boolean
  tableClass?: string
}>(), { page: 1, pageSize: DEFAULT_LIST_PAGE_SIZE, pageSizes: () => [...LIST_PAGE_SIZES], hideWhenEmpty: true, showTotal: true, fill: true })
const emit = defineEmits<{
  'update:page': [page: number]
  'update:pageSize': [size: number]
  sort: [key: string, order: 'asc' | 'desc' | null]
  'row-click': [row: Row, index: number]
  'update:selectedKeys': [keys: (string | number)[]]
  'update:expandedRowKeys': [keys: (string | number)[]]
}>()
const slots: Slots = useSlots()
const cellSlots = (): string[] => Object.keys(slots).filter(key => key.startsWith('cell-') || key === 'expand')
const body = ref<HTMLElement>()
const paged = computed(() => props.total !== undefined && (props.total > 0 || !props.hideWhenEmpty))
watch(() => [props.page, props.pageSize, props.filtered], () => {
  const scroller = body.value?.querySelector('[data-slot=table-container]')
  if (scroller) scroller.scrollTop = 0
}, { flush: 'post' })
const { t } = useBlueLocale()
</script>
<template>
  <div class="flex min-h-0 min-w-0 flex-col gap-3" :class="props.class" :style="props.style">
    <div v-if="slots.toolbar || slots.actions" class="flex shrink-0 flex-wrap items-center gap-2">
      <slot name="toolbar" />
      <div v-if="slots.actions" class="ml-auto flex flex-wrap gap-2"><slot name="actions" /></div>
    </div>
    <div v-if="data?.length" ref="body" class="paged-table-body flex min-h-0 max-w-full min-w-0 flex-col overflow-hidden rounded-lg border" :class="fill ? 'flex-1' : 'shrink-0'">
      <ETable v-bind="$attrs" :class="tableClass" :data="data" :loading="loading"
        @sort="(key, order) => emit('sort', key, order)" @row-click="(row, i) => emit('row-click', row, i)"
        @update:selected-keys="emit('update:selectedKeys', $event)" @update:expanded-row-keys="emit('update:expandedRowKeys', $event)">
        <template v-for="name in cellSlots()" #[name]="scope"><slot :name="name" v-bind="scope" /></template>
      </ETable>
    </div>
    <div v-else class="paged-table-empty grid min-h-28 place-items-center" :class="fill && 'flex-1'">
      <ESpinner v-if="loading" />
      <slot v-else name="empty"><EEmpty :title="t('暂无数据', 'No data')" /></slot>
    </div>
    <slot v-if="paged" name="pagination" :page="page" :page-size="pageSize" :total="total">
      <EPagination :total="total!" :model-value="page" :page-size="pageSize" :page-sizes="pageSizes"
        :show-total="showTotal" :show-size-changer="pageSizes.length > 0" @update:model-value="emit('update:page', $event)"
        @update:page-size="emit('update:pageSize', $event)" />
    </slot>
  </div>
</template>
