<script setup lang="ts">
import { computed } from 'vue'
import { Button } from '../../ui/button'
import { HoverCard, HoverCardContent, HoverCardTrigger } from '../../ui/hover-card'
import { Progress } from '../../ui/progress'

defineOptions({ inheritAttrs: false })
/** used 和 limit 均为 token 数量。未取得有效上限时不显示进度。 */
const props = defineProps<{ used: number, limit: number }>()
const open = defineModel<boolean>('open')
const percent = computed(() => props.limit > 0
  ? Math.min(100, Math.max(0, Math.round(props.used / props.limit * 100)))
  : null)
</script>

<template>
  <HoverCard v-model:open="open" :open-delay="10" :close-delay="100">
    <HoverCardTrigger as-child>
      <Button type="button" variant="outline" size="sm" v-bind="$attrs" @click="open = true">
        上下文 {{ percent === null ? '—' : percent + '%' }}
      </Button>
    </HoverCardTrigger>
    <HoverCardContent class="flex w-64 flex-col gap-3">
      <div class="flex items-center justify-between gap-3 text-sm">
        <span class="font-medium">上下文</span>
        <span class="text-muted-foreground">{{ used.toLocaleString() }} / {{ limit > 0 ? limit.toLocaleString() : '—' }}</span>
      </div>
      <Progress v-if="percent !== null" :model-value="percent" aria-label="上下文使用率" />
      <slot />
    </HoverCardContent>
  </HoverCard>
</template>
