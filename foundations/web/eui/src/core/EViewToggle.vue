<script setup lang="ts">
import { LayoutGrid, List } from 'lucide-vue-next'
import { ToggleGroup, ToggleGroupItem } from '../ui/toggle-group'
import { useBlueLocale } from './locale'

/** 视图由宿主保存，重复点击当前项保持选中。 */
const view = defineModel<'grid' | 'list'>({ required: true })
const { t } = useBlueLocale()
</script>

<template>
  <ToggleGroup type="single" variant="outline" :model-value="view" :aria-label="t('切换视图', 'Change view')"
    @update:model-value="value => { if (value === 'grid' || value === 'list') view = value }">
    <ToggleGroupItem v-for="key in (['grid', 'list'] as const)" :key="key" :value="key"
      :aria-label="key === 'grid' ? t('网格', 'Grid') : t('列表', 'List')"
      class="max-sm:size-11 max-sm:px-0 data-[state=on]:bg-primary data-[state=on]:text-primary-foreground">
      <component :is="key === 'grid' ? LayoutGrid : List" aria-hidden="true" class="size-4" />
      <span class="max-sm:hidden">{{ key === 'grid' ? t('网格', 'Grid') : t('列表', 'List') }}</span>
    </ToggleGroupItem>
  </ToggleGroup>
</template>
