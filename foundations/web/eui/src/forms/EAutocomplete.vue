<script setup lang="ts">
import { useBlueLocale } from '../core/locale'
import { ref, watch } from 'vue'
import type { AutocompleteOption } from '../components/autocomplete/types'
import { Combobox, ComboboxAnchor, ComboboxInput, ComboboxItem, ComboboxList, ComboboxViewport } from '../ui/combobox'
import { useFieldAttrs } from './fields'
const { t } = useBlueLocale()

defineOptions({ inheritAttrs: false })
/** 输入文本与选择结果独立，远程建议由调用方获取，仅展示最后一次输入对应的结果。 */
const props = defineProps<{
  modelValue?: string
  fetchSuggestions: (query: string) => Promise<AutocompleteOption[]>
  debounce?: number
  disabled?: boolean
}>()
const emit = defineEmits<{ 'update:modelValue': [value: string]; select: [option: AutocompleteOption] }>()
const field = useFieldAttrs()
const query = ref('')
const options = ref<AutocompleteOption[]>([])
const failed = ref(false)
watch(query, (text, _, cleanup) => {
  options.value = []
  failed.value = false
  if (!text.trim()) return
  let current = true
  const timer = setTimeout(async () => {
    try {
      const results = await props.fetchSuggestions(text)
      if (current) options.value = results
    } catch (error) {
      if (!current) return
      console.warn('获取建议失败', error)
      failed.value = true
    }
  }, props.debounce ?? 0)
  cleanup(() => { current = false; clearTimeout(timer) })
})
function input(value: string) {
  query.value = value
  emit('update:modelValue', value)
}
function select(option: AutocompleteOption) {
  query.value = ''
  emit('update:modelValue', option.label)
  emit('select', option)
}
</script>

<template>
  <Combobox ignore-filter :disabled="disabled" :reset-search-term-on-blur="false" :reset-search-term-on-select="false">
    <ComboboxAnchor class="w-full rounded-md border border-input">
      <ComboboxInput v-bind="{ ...field, ...$attrs }" :model-value="modelValue" @update:model-value="input" />
    </ComboboxAnchor>
    <ComboboxList v-if="options.length || failed" class="w-(--reka-combobox-trigger-width)">
      <ComboboxViewport class="max-h-64 overflow-auto">
        <p v-if="failed" role="alert" class="p-2 text-sm text-destructive">{{ t('建议加载失败，请重新输入。', 'Unable to load suggestions. Try typing again.') }}</p>
        <ComboboxItem v-for="item in options" :key="item.value" :value="item.value" @select="select(item)">{{ item.label }}</ComboboxItem>
      </ComboboxViewport>
    </ComboboxList>
  </Combobox>
</template>
