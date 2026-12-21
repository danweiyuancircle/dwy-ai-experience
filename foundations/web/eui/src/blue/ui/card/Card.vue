<script setup lang="ts">
import type { HTMLAttributes } from "vue"
import { cn } from "../../../utils/cn"

const props = defineProps<{
  class?: HTMLAttributes["class"]
  title?: string
}>()
</script>

<template>
  <div
    data-slot="card"
    :class="
      cn(
        'bg-card text-card-foreground flex flex-col gap-6 rounded-xl border py-6 shadow-sm',
        props.class,
      )
    "
  >
    <div v-if="props.title || $slots.action" class="flex items-center justify-between px-6">
      <h3 v-if="props.title" data-slot="card-title" class="font-semibold">{{ props.title }}</h3>
      <slot name="action" />
    </div>
    <slot />
  </div>
</template>
