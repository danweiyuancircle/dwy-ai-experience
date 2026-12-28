<script setup lang="ts">
import { useBlueLocale } from '../../core/locale'
import { ChevronLeft, ChevronRight, MoreHorizontal } from 'lucide-vue-next'
import { Pagination, PaginationContent, PaginationItem, PaginationEllipsis, PaginationPrevious, PaginationNext } from '../../ui/pagination'
import { ESelect } from '../../forms'

/** 页码从 1 开始，服务器分页时由外层按事件重新查询。 */
defineProps<{ total: number; modelValue?: number; pageSize: number; pageSizes?: number[]; showSizeChanger?: boolean; showTotal?: boolean }>()
defineEmits<{ 'update:modelValue': [page: number]; 'update:pageSize': [size: number] }>()
const { t } = useBlueLocale()
</script>
<template>
  <div data-slot="pagination-wrapper" class="@container flex max-w-full shrink-0 flex-wrap items-center justify-center gap-x-2 gap-y-1 py-2 text-sm">
    <span v-if="showTotal" class="text-muted-foreground">{{ t('共 ' + total + ' 条', total + (total === 1 ? ' item' : ' items')) }}</span>
    <ESelect v-if="showSizeChanger && pageSizes?.length" class="w-auto" :aria-label="t('每页条数', 'Items per page')" :model-value="pageSize"
      :options="pageSizes.map(value => ({ label: value + t(' 条/页', ' per page'), value }))"
      @update:model-value="value => { if (typeof value === 'number') $emit('update:pageSize', value) }" />
    <Pagination :aria-label="t('分页', 'Pagination')" class="mx-0 w-auto min-w-0 max-w-full" :total="total" :items-per-page="pageSize" :page="modelValue" :sibling-count="1"
      @update:page="$emit('update:modelValue', $event)">
      <PaginationContent v-slot="{ items }" class="flex-wrap justify-center">
        <PaginationPrevious :aria-label="t('上一页', 'Previous page')"><ChevronLeft /></PaginationPrevious>
        <template v-for="(item, i) in items" :key="i">
          <PaginationItem v-if="item.type === 'page'" :value="item.value" :aria-label="t('第 ' + item.value + ' 页', 'Page ' + item.value)" :is-active="item.value === (modelValue ?? 1)"
            :aria-current="item.value === (modelValue ?? 1) ? 'page' : undefined"
            :class="item.value === (modelValue ?? 1) ? 'border-primary bg-primary text-primary-foreground hover:bg-primary/90 hover:text-primary-foreground' : '@max-[26rem]:hidden'">{{ item.value }}</PaginationItem>
          <PaginationEllipsis v-else :index="i"><MoreHorizontal class="size-4" /><span class="sr-only">{{ t('更多页', 'More pages') }}</span></PaginationEllipsis>
        </template>
        <PaginationNext :aria-label="t('下一页', 'Next page')"><ChevronRight /></PaginationNext>
      </PaginationContent>
    </Pagination>
  </div>
</template>
