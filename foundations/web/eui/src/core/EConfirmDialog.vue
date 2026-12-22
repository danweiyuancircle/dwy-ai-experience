<script setup lang="ts">
import { useBlueLocale } from './locale'
import { AlertDialog, AlertDialogContent, AlertDialogTitle, AlertDialogDescription, AlertDialogFooter, AlertDialogHeader } from '../ui/alert-dialog'
import EButton from './EButton.vue'
import type { EConfirmDialogProps, EConfirmDialogEmits } from '../components/confirm-dialog/types'
const { t } = useBlueLocale()
defineProps<EConfirmDialogProps & { alertOnly?: boolean }>()
const emit = defineEmits<EConfirmDialogEmits>()
function finish(confirmed: boolean) {
  if (confirmed) emit('confirm')
  else emit('cancel')
  emit('update:open', false)
}
</script>
<template>
  <AlertDialog :open="open" @update:open="!$event && finish(false)">
    <AlertDialogContent class="max-h-[90dvh] overflow-auto [overflow-wrap:anywhere]" :class="$props.class">
      <AlertDialogHeader>
        <AlertDialogTitle>{{ title }}</AlertDialogTitle>
        <AlertDialogDescription class="whitespace-pre-wrap"><slot>{{ message }}</slot></AlertDialogDescription>
      </AlertDialogHeader>
      <AlertDialogFooter>
        <EButton v-if="!alertOnly" class="eui-msgbox-cancel" variant="outline" @click="finish(false)">{{ cancelText ?? t('取消', 'Cancel') }}</EButton>
        <EButton class="eui-msgbox-confirm" :variant="type === 'error' ? 'destructive' : 'default'" @click="finish(true)">{{ confirmText ?? t('确定', 'Confirm') }}</EButton>
      </AlertDialogFooter>
    </AlertDialogContent>
  </AlertDialog>
</template>
