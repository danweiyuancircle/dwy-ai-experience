<script setup lang="ts">
import type { Question, EQuestionnaireProps } from './types'
import { EInput } from '../input'
import { ERadio } from '../radio'
defineProps<EQuestionnaireProps>()
defineEmits<{ 'update:modelValue': [answers: EQuestionnaireProps['modelValue']] }>()
</script>
<template>
  <div class="space-y-4">
    <fieldset v-for="q in questions" :key="q.key" class="min-w-0 text-sm">
      <legend class="mb-2 font-medium">{{ q.label }}</legend>
      <ERadio v-if="q.options" :options="q.options" :model-value="modelValue[q.key]"
        @update:model-value="$emit('update:modelValue', { ...modelValue, [q.key]: $event })" />
      <EInput v-else :aria-label="q.label" :model-value="modelValue[q.key]"
        @update:model-value="$emit('update:modelValue', { ...modelValue, [q.key]: $event })" />
    </fieldset>
  </div>
</template>
