<script setup lang="ts">
import { useBlueLocale } from '../../core/locale'
import { ESelect } from '../../forms'
import type { Option } from '../../types'
import ERecordSearch from './ERecordSearch.vue'
/** 列表关键词与可选单项筛选，filters 插槽用于附加条件。 */
defineProps<{ placeholder: string; maxlength: number; loading?: boolean; options?: Option[]; filterLabel?: string }>()
const keyword = defineModel<string>({ required: true })
const filter = defineModel<string | number>('filter')
defineEmits<{ search: [] }>()
const { t } = useBlueLocale()
</script>
<template>
  <div class="flex min-w-0 flex-1 basis-80 flex-wrap items-center gap-2">
    <ERecordSearch v-model="keyword" class="w-full sm:max-w-80" :placeholder="placeholder" :maxlength="maxlength"
      :loading="loading" input-class="flex-1" @search="$emit('search')" />
    <ESelect v-if="options?.length" class="w-36" :options="options" :aria-label="filterLabel ?? t('筛选条件', 'Filter')" :model-value="filter"
      @update:model-value="value => { if (typeof value === 'number' || typeof value === 'string') filter = value }" />
    <slot name="filters" />
  </div>
</template>
