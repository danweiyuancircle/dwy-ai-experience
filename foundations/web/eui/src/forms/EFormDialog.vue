<script setup lang="ts">
import { useBlueLocale } from '../core/locale'
import { EButton, EDialog } from '../core/index'
import type { EFormDialogProps, EFormDialogEmits } from '../components/form-dialog/types'
const { t } = useBlueLocale()

/** form 指向原生表单时由表单处理提交，未指定时仅派发 confirm。 */
const props = withDefaults(defineProps<EFormDialogProps>(), {
  showClose: true,
})
const emit = defineEmits<EFormDialogEmits>()
function cancel() {
  if (props.loading) return
  emit('cancel')
  emit('update:open', false)
}
</script>

<template>
  <EDialog :open="open" :title="title" :description="description" :max-width="size"
    :show-close="showClose && !loading" :close-on-click-modal="!loading" :close-on-press-escape="!loading"
    @update:open="!loading && emit('update:open', $event)">
    <slot />
    <template #footer>
      <slot name="footer-leading" />
      <EButton variant="outline" type="button" :disabled="loading" @click="cancel">{{ cancelText ?? t('取消', 'Cancel') }}</EButton>
      <EButton :type="form ? 'submit' : 'button'" :form="form" :loading="loading" :disabled="confirmDisabled"
        @click="!form && !loading && !confirmDisabled && emit('confirm')">{{ confirmText ?? t('确定', 'Confirm') }}</EButton>
    </template>
  </EDialog>
</template>
