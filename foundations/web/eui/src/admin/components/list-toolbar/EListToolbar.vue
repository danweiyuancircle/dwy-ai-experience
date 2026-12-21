<script setup lang="ts">
import { ELabel, ESelect, type Option } from '../../../index'
import ERecordSearch from '../record-search/ERecordSearch.vue'

defineOptions({ name: 'EListToolbar' })
defineProps<{
  /** 查询提示，也是输入框的辅助名称。 */
  placeholder: string
  /** 与业务接口接受的字符上限一致。 */
  maxlength: number
  /** 查询中仅禁用提交按钮。 */
  loading?: boolean
  /** 单选条件。全部项由调用方提供，值使用非空字符串或数字。 */
  options?: Option[]
  /** 下拉框的辅助名称。 */
  filterLabel?: string
}>()
/** 编辑中的关键词。只在 search 时提交。 */
const keyword = defineModel<string>({ required: true })
/** 单选筛选项，变化后由页面决定是否立即请求。 */
const filter = defineModel<string | number>('filter')
defineEmits<{ search: [] }>()
</script>

<template>
  <div class="flex min-w-0 flex-1 basis-80 flex-wrap items-center gap-2">
    <div class="flex w-full sm:max-w-80 items-center gap-2">
      <ERecordSearch v-model="keyword" input-class="flex-1" :placeholder="placeholder" :maxlength="maxlength"
        :loading="loading" @search="$emit('search')" />
    </div>
    <ELabel v-if="options?.length" class="max-sm:w-full">
      <span class="sr-only">{{ filterLabel ?? '筛选条件' }}</span>
      <ESelect :model-value="filter" class="w-36 max-sm:w-full" :options="options"
        @update:model-value="value => { if (typeof value === 'string' || typeof value === 'number') filter = value }" />
    </ELabel>
    <slot name="filters" />
  </div>
</template>
