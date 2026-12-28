<script setup lang="ts">
import { Card, CardAction, CardContent, CardFooter, CardHeader, CardTitle } from '../ui/card'
import { useSlots } from 'vue'

/** title 与 action 生成快捷标题栏。header 可替换整行，footer 用于底部操作。 */
defineProps<{ title?: string }>()
const slots = useSlots()
const structured = () => !!(slots.header || slots.footer)
</script>

<template>
  <Card :class="structured() && 'min-w-0 gap-3 py-0 shadow-none'">
    <CardHeader v-if="$slots.header" class="flex items-start justify-between gap-3 px-4 pt-4 [overflow-wrap:anywhere]">
      <slot name="header" />
    </CardHeader>
    <CardHeader v-else-if="title || $slots.action" :class="structured() && 'px-4 pt-4'">
      <CardTitle v-if="title">{{ title }}</CardTitle>
      <CardAction v-if="$slots.action"><slot name="action" /></CardAction>
    </CardHeader>
    <CardContent v-if="structured()" class="flex min-w-0 flex-1 flex-col gap-2 px-4 [overflow-wrap:anywhere]"
      :class="{ 'pt-4': !$slots.header && !title && !$slots.action, 'pb-4': !$slots.footer }">
      <slot />
    </CardContent>
    <slot v-else />
    <CardFooter v-if="$slots.footer" class="flex-wrap gap-2 border-t px-4 py-2 [.border-t]:pt-2 max-sm:[&_[data-slot=button]]:min-h-11">
      <slot name="footer" />
    </CardFooter>
  </Card>
</template>
