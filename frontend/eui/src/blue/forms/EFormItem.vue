<script setup lang="ts">
import { computed, inject, provide, useId } from 'vue'
import { FORM_ITEM_INJECTION_KEY } from '../../composables/useFormField'
import { Label } from '../ui/label'
import { errorsKey } from './validation'

/** prop 对应模型上的字段，required 仅作必填标记。 */
const props = defineProps<{ prop?: string; label?: string; required?: boolean }>()
const id = useId()
const errors = inject(errorsKey, null)
const error = computed(() => props.prop ? errors?.value[props.prop] : undefined)
provide(FORM_ITEM_INJECTION_KEY, { id, name: props.prop, error })
</script>

<template>
  <div class="grid min-w-0 gap-2">
    <Label v-if="label" :for="id + '-form-item'">{{ label }}<span v-if="required" aria-hidden="true" class="text-destructive">*</span></Label>
    <slot />
    <span v-if="error" :id="id + '-form-item-message'" role="alert" class="text-sm text-destructive">{{ error }}</span>
  </div>
</template>
