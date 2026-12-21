<script setup lang="ts">
import type { EActivityLogProps } from './types'
import { UserRound } from 'lucide-vue-next'
defineProps<EActivityLogProps>()
</script>
<template>
  <ol class="divide-y text-sm">
    <li v-for="item in items" :key="item.id" class="flex flex-wrap items-center gap-2 break-all py-3">
      <UserRound class="size-4" /><span class="text-muted-foreground">{{ item.time }}</span>
      <strong>{{ item.actor }}</strong>{{ item.action }}
      <del v-if="item.before !== undefined" class="text-muted-foreground">{{ item.before }}</del>
      <span v-if="item.after !== undefined">→ {{ item.after }}</span>
    </li>
  </ol>
</template>
