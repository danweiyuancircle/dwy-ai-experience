<!--
  配置中心的一张场景卡。
  当前值由列表接口算好。问号不打开编辑。
-->
<script setup lang="ts">
import { EBadge, EButton, ECard } from '../../../index'
import { formatDateTime } from '../../../kit'
import { CircleHelp } from 'lucide-vue-next'
import type { ConfigGroupBrief } from '../model/types'

defineOptions({ name: 'EConfigGroupCard' })

defineProps<{
  /** 场景。示例：限流阈值。 */
  group: ConfigGroupBrief
}>()

const emit = defineEmits<{
  /** 打开编辑。 */
  open: []
  /** 打开作用、场景、影响。 */
  help: []
}>()
</script>

<template>
  <ECard
    class="relative transition-shadow hover:shadow-md focus-within:ring-2 focus-within:ring-ring"
  >
    <div class="flex flex-col gap-2">
      <div class="flex items-center justify-between gap-2">
        <div class="flex min-w-0 items-center gap-1">
          <div class="truncate text-base font-medium">{{ group.group_title }}</div>
          <EButton
            variant="ghost"
            size="icon-sm"
            class="relative z-10"
            data-testid="config-group-help"
            aria-label="说明"
            type="button"
            @click.stop="emit('help')"
            @pointerdown.stop
          >
            <CircleHelp class="size-4" />
          </EButton>
        </div>
        <EBadge v-if="group.group_kind" variant="secondary">{{ group.group_kind }}</EBadge>
      </div>
      <p class="text-sm text-muted-foreground">{{ group.group_description }}</p>
      <ul v-if="group.highlights?.length" class="space-y-1 text-sm">
        <li v-for="item in group.highlights" :key="item.label" class="flex justify-between gap-4">
          <span class="text-muted-foreground">{{ item.label }}</span>
          <span class="truncate">{{ item.text }}</span>
        </li>
      </ul>
      <div class="flex items-center justify-between text-sm text-muted-foreground">
        <span>{{ group.item_count }} 项</span>
        <span v-if="group.updated_at">更新 {{ formatDateTime(group.updated_at) }}</span>
        <EButton
          type="button"
          variant="link"
          class="static h-auto p-0 after:absolute after:inset-0"
          data-testid="config-group-card"
          :aria-label="'编辑' + group.group_title"
          @click="emit('open')"
        >编辑</EButton>
      </div>
    </div>
  </ECard>
</template>
