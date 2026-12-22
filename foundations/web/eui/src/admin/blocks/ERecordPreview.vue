<script setup lang="ts">
import { ESheet } from '../../core/index'

/** 单条记录速览。调用方传入已授权、已格式化的字段，在 actions 插槽提供详情导航。 */
defineProps<{
  title: string
  fields: readonly { label: string; value: string | number }[]
}>()
const open = defineModel<boolean>('open', { required: true })
</script>

<template>
  <ESheet v-model:open="open" :title="title" :aria-describedby="undefined" class="w-full sm:max-w-md">
    <div class="min-h-0 flex-1 space-y-4 overflow-y-auto px-4 pb-4">
      <dl class="grid grid-cols-[auto_minmax(0,1fr)] gap-x-4 gap-y-3 text-sm">
        <template v-for="field in fields" :key="field.label">
          <dt class="text-muted-foreground">{{ field.label }}</dt>
          <dd class="text-right font-medium [overflow-wrap:anywhere]">{{ field.value }}</dd>
        </template>
      </dl>
      <slot />
    </div>
    <div v-if="$slots.actions" class="flex flex-wrap justify-end gap-2 border-t p-4 pb-[max(1rem,env(safe-area-inset-bottom))]">
      <slot name="actions" />
    </div>
  </ESheet>
</template>
