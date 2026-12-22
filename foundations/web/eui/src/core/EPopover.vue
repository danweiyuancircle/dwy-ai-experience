<script setup lang="ts">
import { Popover, PopoverContent, PopoverTrigger } from '../ui/popover'
defineOptions({ inheritAttrs: false })
const open = defineModel<boolean>('open')
</script>
<template>
  <Popover v-model:open="open"><PopoverTrigger as-child><slot name="trigger" /></PopoverTrigger><PopoverContent v-bind="$attrs"><slot /></PopoverContent></Popover>
</template>
