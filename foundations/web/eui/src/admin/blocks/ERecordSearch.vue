<script setup lang="ts">
import { useBlueLocale } from '../../core/locale'
import { Search } from 'lucide-vue-next'
import { EInput, EButton } from '../../core/index'
defineOptions({ components: { EInput } })
/** 仅发送查询意图，清空后立即恢复未筛选列表。 */
const props = withDefaults(defineProps<{
  modelValue: string; label?: string; placeholder: string; maxlength: number
  loading?: boolean; buttonText?: string; inputClass?: string
}>(), { inputClass: 'w-64' })
const emit = defineEmits<{ 'update:modelValue': [value: string]; search: []; clear: [] }>()
function input(value: string | number | undefined) {
  emit('update:modelValue', String(value ?? ''))
  if ((value === '' || value === undefined) && props.modelValue) {
    emit('clear')
    emit('search')
  }
}
function enter(event: KeyboardEvent) {
  if (event.key !== 'Enter' || event.isComposing || event.keyCode === 229 || props.loading) return
  emit('search')
}
const { t } = useBlueLocale()
</script>
<template>
  <div class="flex min-w-0 flex-wrap items-center gap-2">
    <span v-if="label" class="text-sm text-muted-foreground">{{ label }}</span>
    <EInput :class="inputClass" type="search" :aria-label="label || placeholder" :placeholder="placeholder" :maxlength="maxlength"
      :model-value="modelValue" @update:model-value="input" @keydown="enter" />
    <EButton type="button" :loading="loading" @click="emit('search')"><Search />{{ buttonText ?? t('查询', 'Search') }}</EButton>
  </div>
</template>
