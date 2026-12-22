<script setup lang="ts" generic="T extends Record<string, unknown>">
import { useBlueLocale } from './locale'
import { computed, ref, watch } from 'vue'
import { ChevronLeft, ChevronRight } from 'lucide-vue-next'
import { Table, TableBody, TableCell, TableEmpty, TableHead, TableHeader, TableRow } from '../ui/table'
import { Input } from '../ui/input'
import { Button } from '../ui/button'
const { t } = useBlueLocale()

/** 本地数据表。key 对应字段和同名插槽，pageSize 为正整数，缺省展示全部行。 */
const props = defineProps<{
  columns: { key: string; label: string }[]
  rows: T[]
  searchable?: boolean
  pageSize?: number
}>()
const query = ref('')
const page = ref(1)
const filtered = computed(() => {
  const word = query.value.trim().toLowerCase()
  if (!props.searchable || !word) return props.rows
  return props.rows.filter(row => props.columns.some(({ key }) => String(row[key] ?? '').toLowerCase().includes(word)))
})
const size = computed(() => props.pageSize && props.pageSize > 0 ? props.pageSize : filtered.value.length || 1)
const pages = computed(() => Math.ceil(filtered.value.length / size.value))
watch([query, () => props.pageSize], () => { page.value = 1 })
watch(pages, count => { page.value = Math.min(page.value, count || 1) })
const visible = computed(() => filtered.value.slice((page.value - 1) * size.value, page.value * size.value))
</script>

<template>
  <div class="min-w-0 space-y-3">
    <Input v-if="searchable" v-model="query" type="search" :aria-label="t('搜索表格', 'Search table')" :placeholder="t('搜索…', 'Search…')" class="max-w-sm" />
    <div class="overflow-hidden rounded-lg border">
      <Table>
        <TableHeader><TableRow class="bg-muted/50">
          <TableHead v-for="col in columns" :key="col.key" class="px-4">{{ col.label }}</TableHead>
        </TableRow></TableHeader>
        <TableBody>
          <TableRow v-for="(row, index) in visible" :key="index">
            <TableCell v-for="col in columns" :key="col.key" class="px-4 py-3">
              <slot :name="col.key" :row="row" :value="row[col.key]">{{ row[col.key] }}</slot>
            </TableCell>
          </TableRow>
          <TableEmpty v-if="!visible.length" :colspan="columns.length">{{ t('暂无数据', 'No data') }}</TableEmpty>
        </TableBody>
      </Table>
    </div>
    <div v-if="pages > 1" class="flex items-center justify-end gap-3 text-sm text-muted-foreground">
      <span>{{ page }} / {{ pages }}</span>
      <Button type="button" variant="outline" size="icon-sm" :aria-label="t('上一页', 'Previous page')" :disabled="page === 1" @click="page--"><ChevronLeft /></Button>
      <Button type="button" variant="outline" size="icon-sm" :aria-label="t('下一页', 'Next page')" :disabled="page === pages" @click="page++"><ChevronRight /></Button>
    </div>
  </div>
</template>
