<script setup lang="ts">
import { ESelect } from '../../../core'
import type { Option } from '../../../types'
import { useBlueLocale } from '../../../core/locale'
import ERecordSearch from '../record-search/ERecordSearch.vue'

defineOptions({ name: 'EListToolbar' })
const { t } = useBlueLocale()
defineProps<{
  /** 查询提示，也是输入框的辅助名称。 */
  placeholder: string
  /** 与业务接口接受的字符上限一致。 */
  maxlength: number
  /** 查询中仅禁用提交按钮。 */
  loading?: boolean
  /** 单选条件。全部项由调用方提供，值使用字符串或数字。 */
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
  <div class="@container flex min-w-0 flex-1 basis-80 flex-wrap items-center gap-2">
    <ESelect v-if="options?.length" class="w-full @min-[26rem]:w-36" :options="options"
      :aria-label="filterLabel ?? t('筛选条件', 'Filter')" :model-value="filter"
      @update:model-value="value => { if (typeof value === 'number' || typeof value === 'string') filter = value }" />
    <slot name="filters" />
    <div class="flex w-full min-w-0 items-center gap-2 @min-[26rem]:max-w-80 @min-[26rem]:flex-[1_1_16rem]">
      <ERecordSearch v-model="keyword" input-class="min-w-0 flex-1" :placeholder="placeholder" :maxlength="maxlength"
        :loading="loading" @search="$emit('search')" />
    </div>
  </div>
</template>
