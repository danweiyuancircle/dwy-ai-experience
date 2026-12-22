<script setup lang="ts">
import { EButton, ECard, ECardContent } from '../../core/index'
defineOptions({ components: { ECard } })
/** 记录详情头部。没有身份信息时仍保留返回按钮和空态内容。 */
defineProps<{ title?: string; backLabel?: string }>()
defineEmits<{ back: [] }>()
</script>
<template>
  <div class="space-y-4">
    <EButton v-if="backLabel" variant="outline" size="sm" type="button" @click="$emit('back')">{{ backLabel }}</EButton>
    <ECard v-if="title" :title="title">
      <ECardContent class="flex flex-wrap items-center gap-3">
        <div class="mr-auto space-y-1">
          <div class="flex flex-wrap items-center gap-2"><h3 class="font-semibold">{{ title }}</h3><slot name="meta" /></div>
          <div class="text-sm text-muted-foreground"><slot name="description" /></div>
        </div>
        <slot name="actions" />
      </ECardContent>
    </ECard>
    <slot />
  </div>
</template>
