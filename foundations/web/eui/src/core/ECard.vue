<script setup lang="ts">
import { Card, CardAction, CardHeader, CardTitle } from '../ui/card'

/** title 与 action 生成快捷标题栏。自行组合 ECardHeader 时省略两者。 */
defineProps<{ title?: string }>()
</script>

<template>
  <Card>
    <CardHeader v-if="title || $slots.action">
      <CardTitle v-if="title">{{ title }}</CardTitle>
      <CardAction v-if="$slots.action"><slot name="action" /></CardAction>
    </CardHeader>
    <slot />
  </Card>
</template>
