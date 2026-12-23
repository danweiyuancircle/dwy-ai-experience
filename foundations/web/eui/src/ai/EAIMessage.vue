<script setup lang="ts">
import { Bubble, BubbleContent } from '../ui/bubble'

/** 角色决定对齐和气泡样式。正文与操作由插槽提供，不解析 HTML。 */
defineProps<{ role: 'user' | 'assistant' }>()
</script>

<template>
  <Bubble :align="role === 'user' ? 'end' : 'start'" :variant="role === 'user' ? 'muted' : 'ghost'">
    <BubbleContent class="whitespace-pre-wrap wrap-anywhere"><slot /></BubbleContent>
    <slot name="actions" />
  </Bubble>
</template>
