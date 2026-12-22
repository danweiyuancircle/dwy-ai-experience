<script setup lang="ts">
import { EBadge } from '../../core/index'
defineOptions({ components: { EBadge } })
import { STATUS_TONE, type StatusTone } from '../../utils/status-tone'
/** 仅映射色调，状态文案由业务传入。 */
defineProps<{ tone: StatusTone; label: string }>()
</script>
<template>
  <EBadge variant="outline" :class="['font-normal', STATUS_TONE[tone]]">{{ label }}</EBadge>
</template>
