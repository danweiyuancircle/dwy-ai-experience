<script setup lang="ts">
import { Button } from '../../ui/button'
import { HoverCard, HoverCardContent, HoverCardTrigger } from '../../ui/hover-card'
import { sourceUrl, type Source } from './source'

defineOptions({ inheritAttrs: false })
/** 正文中的引用标记。默认显示域名，插槽可改用序号。 */
defineProps<{ source: Source }>()
const open = defineModel<boolean>('open')
</script>

<template>
  <HoverCard v-model:open="open" :open-delay="10" :close-delay="100">
    <HoverCardTrigger as-child>
      <Button type="button" variant="secondary" size="xs" v-bind="$attrs" @click="open = true">
        <slot>{{ sourceUrl(source.url)?.hostname ?? source.title }}</slot>
      </Button>
    </HoverCardTrigger>
    <HoverCardContent class="flex w-64 flex-col gap-1">
      <div class="font-medium">{{ source.title }}</div>
      <p v-if="source.description" class="text-muted-foreground">{{ source.description }}</p>
    </HoverCardContent>
  </HoverCard>
</template>
