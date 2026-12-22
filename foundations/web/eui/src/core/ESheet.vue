<script setup lang="ts">
import { Sheet, SheetContent, SheetHeader, SheetTitle } from '../ui/sheet'
defineOptions({ inheritAttrs: false })
const open = defineModel<boolean>('open')
defineProps<{ title: string; side?: 'left' | 'right' | 'top' | 'bottom' }>()
</script>
<template>
  <Sheet v-model:open="open"><SheetContent class="max-h-dvh overflow-y-auto [overflow-wrap:anywhere]" :side="side" v-bind="$attrs"><SheetHeader><SheetTitle>{{ title }}</SheetTitle></SheetHeader><slot /></SheetContent></Sheet>
</template>
