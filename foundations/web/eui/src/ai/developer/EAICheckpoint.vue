<script setup lang="ts">
import { RotateCcw } from 'lucide-vue-next'
import { Button } from '../../ui/button'
import { Marker, MarkerContent } from '../../ui/marker'

/** 恢复前的确认和实际回退交由宿主处理。 */
defineProps<{ label: string, disabled?: boolean }>()
defineEmits<{ restore: [] }>()
</script>

<template>
  <Marker variant="separator">
    <MarkerContent class="inline-flex items-center gap-2">
      {{ label }}
      <Button type="button" size="xs" variant="outline" :aria-label="`恢复到${label}`" :disabled="disabled" @click="$emit('restore')">
        <RotateCcw />恢复
      </Button>
    </MarkerContent>
  </Marker>
</template>
