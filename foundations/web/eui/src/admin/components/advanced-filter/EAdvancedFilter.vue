<script setup lang="ts">
import type { FilterRule, EAdvancedFilterProps } from './types'
import { ref, watch } from 'vue'
import { EButton, EInput, ESelect } from '../../../index'
import { ListFilter, Plus, X } from 'lucide-vue-next'

const props = defineProps<EAdvancedFilterProps>()
const emit = defineEmits<{ 'update:modelValue': [rules: FilterRule[]], save: [rules: FilterRule[]] }>()
const open = ref(false)
const draft = ref<FilterRule[]>([])
const operators = [{ label: '等于', value: 'eq' }, { label: '包含', value: 'contains' }, { label: '不等于', value: 'ne' }]
function add() {
  draft.value.push({ field: props.fields[0].key, operator: 'eq', value: '' })
}
function load(rules: FilterRule[]) {
  draft.value = rules.map(rule => ({ ...rule }))
  if (!rules.length && props.fields.length) add()
}
watch(() => props.modelValue, load, { immediate: true })
function apply(reset = false) {
  emit('update:modelValue', reset ? [] : draft.value.filter(r => r.value.trim()).map(r => ({ ...r })))
}
</script>
<template>
  <div class="space-y-2">
    <EButton type="button" variant="outline" :aria-expanded="open" :disabled="!fields.length" @click="open = !open">
      <ListFilter />高级筛选{{ modelValue.length ? ' (' + modelValue.length + ')' : '' }}
    </EButton>
    <form v-if="open" class="space-y-3 rounded-md bg-muted/50 p-3" @submit.prevent="apply()">
      <EButton v-for="preset in presets" :key="preset.label" type="button" size="sm" variant="ghost" @click="load(preset.rules)">{{ preset.label }}</EButton>
      <div v-for="(rule, index) in draft" :key="index" class="flex flex-wrap items-center gap-2">
        <ESelect v-model="rule.field" aria-label="字段" class="w-36" :options="fields.map(f => ({ value: f.key, label: f.label }))" />
        <ESelect v-model="rule.operator" aria-label="运算符" class="w-32" :options="operators" />
        <EInput v-model="rule.value" class="min-w-28 flex-1" aria-label="筛选值" />
        <EButton type="button" size="icon" variant="ghost" aria-label="删除条件" @click="draft.splice(index, 1)"><X /></EButton>
      </div>
      <div class="flex flex-wrap gap-2">
        <EButton type="button" variant="outline" class="mr-auto" @click="add"><Plus />添加条件</EButton>
        <EButton v-if="presets" type="button" variant="outline" :disabled="!draft.length || draft.some(r => !r.value.trim())" @click="emit('save', draft.map(r => ({ ...r })))">保存方案</EButton>
        <EButton type="button" variant="outline" @click="apply(true)">重置</EButton>
        <EButton type="submit">应用</EButton>
      </div>
    </form>
  </div>
</template>
