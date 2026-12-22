<script setup lang="ts">
import { Input } from '../ui/input'
import { useFormField } from '../composables/useFormField'
const value = defineModel<string | number>()
const field = useFormField()
/** 长度由原生输入框限制。 */
defineProps<{ maxlength?: string | number }>()
</script>
<template>
  <Input v-model="value" :id="field?.formItemId" :name="field?.name" :maxlength="maxlength"
    :aria-invalid="!!field?.error.value" :aria-describedby="field?.error.value ? field.formMessageId : undefined" />
</template>
