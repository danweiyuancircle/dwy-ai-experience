<script setup lang="ts">
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription, DialogFooter } from '../ui/dialog'
import type { EDialogProps, EDialogEmits } from '../components/dialog/types'
defineOptions({ inheritAttrs: false })
withDefaults(defineProps<Pick<EDialogProps,'open'|'title'|'description'|'showClose'|'maxWidth'|'closeOnClickModal'|'closeOnPressEscape'|'destroyOnClose'>>(), {
  showClose: true, closeOnClickModal: true, closeOnPressEscape: true, destroyOnClose: true,
})
const emit = defineEmits<EDialogEmits>()
</script>
<template>
  <Dialog :open="open" :unmount-on-hide="destroyOnClose" @update:open="emit('update:open', $event)">
    <DialogContent v-bind="description ? $attrs : { 'aria-describedby': undefined, ...$attrs }" class="max-h-[90dvh] w-[calc(100%-2rem)] overflow-auto [overflow-wrap:anywhere] max-sm:p-4" :style="{ maxWidth }" :show-close-button="showClose"
      @escape-key-down="!closeOnPressEscape && $event.preventDefault()"
      @interact-outside="!closeOnClickModal && $event.preventDefault()">
      <DialogHeader>
        <DialogTitle><slot name="title">{{ title }}</slot></DialogTitle>
        <DialogDescription v-if="description">{{ description }}</DialogDescription>
      </DialogHeader>
      <slot />
      <DialogFooter v-if="$slots.footer"><slot name="footer" /></DialogFooter>
    </DialogContent>
  </Dialog>
</template>
