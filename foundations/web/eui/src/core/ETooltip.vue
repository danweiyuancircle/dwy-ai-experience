<script setup lang="ts">
import { Tooltip, TooltipProvider, TooltipTrigger, TooltipContent } from '../ui/tooltip'
defineOptions({ inheritAttrs: false })
defineProps<{ content: string; class?: string; disabled?: boolean; trigger?: 'hover' }>()
</script>
<template>
  <slot v-if="disabled" />
  <TooltipProvider v-else><Tooltip><TooltipTrigger as-child><slot /></TooltipTrigger>
    <TooltipContent :class="$props.class" v-bind="$attrs">{{ content }}</TooltipContent></Tooltip></TooltipProvider>
</template>
