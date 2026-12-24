<script setup lang="ts">
import { DropdownMenu, DropdownMenuContent, DropdownMenuTrigger, DropdownMenuItem, DropdownMenuSeparator } from '../ui/dropdown-menu'
import type { EDropdownProps } from '../components/dropdown/types'
defineProps<Pick<EDropdownProps,'items'|'align'|'side'|'sideOffset'>>()
const emit = defineEmits<{ select: [key: string] }>()
</script>
<template>
  <DropdownMenu>
    <DropdownMenuTrigger as-child><slot /></DropdownMenuTrigger>
    <DropdownMenuContent :side="side" :align="align" :side-offset="sideOffset">
      <template v-for="item in items" :key="item.key">
        <DropdownMenuSeparator v-if="item.divided" />
        <DropdownMenuItem :as="item.href ? 'a' : 'div'" :href="item.disabled ? undefined : item.href"
          :disabled="item.disabled" :variant="item.variant" @select="emit('select', item.key)">
          <component v-if="item.icon" :is="item.icon" />{{ item.label }}
        </DropdownMenuItem>
      </template>
    </DropdownMenuContent>
  </DropdownMenu>
</template>
