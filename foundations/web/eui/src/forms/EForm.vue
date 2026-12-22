<script setup lang="ts">
import { useBlueLocale } from '../core/locale'
import { provide, ref, watch } from 'vue'
import type { EFormExpose, EFormProps } from '../components/form/types'
import { errorsKey, validateModel } from './validation'
const { t, locale } = useBlueLocale()

/** 接收受控模型与规则，校验通过后向父级提交。 */
const props = defineProps<Pick<EFormProps, 'model' | 'rules' | 'disabled' | 'labelPosition'>>()
const emit = defineEmits<{ submit: [model: Record<string, any>] }>()
const errors = ref<Record<string, string>>({})
provide(errorsKey, errors)
const initial = { ...props.model }
let revision = 0
const checkModel = () => validateModel(props.rules, { ...props.model }, t('请检查输入', 'Check your input'))
watch(() => props.model, () => { revision++ }, { deep: true, flush: 'sync' })

watch(locale, async () => {
  const current = ++revision
  if (!Object.keys(errors.value).length) return
  const result = await checkModel()
  if (current !== revision) return
  for (const key of Object.keys(errors.value)) {
    if (result[key]) errors.value[key] = result[key]
    else delete errors.value[key]
  }
}, { flush: 'post' })

async function validate(field?: string) {
  const current = revision
  const result = await checkModel()
  if (current !== revision) return false
  if (field) {
    if (result[field]) errors.value[field] = result[field]
    else delete errors.value[field]
    return !result[field]
  }
  errors.value = result
  return !Object.keys(result).length
}
async function submit() {
  if (!props.disabled && await validate() && !props.disabled) emit('submit', props.model ?? {})
}
function clearValidate() {
  revision++
  errors.value = {}
}
defineExpose<EFormExpose>({
  validate, validateField: validate, clearValidate,
  resetFields() {
    if (props.model) Object.assign(props.model, initial)
    clearValidate()
  },
})
</script>

<template>
  <form @submit.prevent="submit">
    <fieldset :disabled="disabled" class="grid min-w-0 gap-4">
      <slot />
    </fieldset>
    <p v-if="errors['']" role="alert" class="text-sm text-destructive">{{ errors[''] }}</p>
  </form>
</template>
