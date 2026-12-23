<script setup lang="ts">
import { Button } from '../../ui/button'

/** 返回完整提示词。可用默认插槽自定义短标签，是否发送由宿主决定。 */
defineProps<{ prompt: string }>()
defineEmits<{ select: [prompt: string] }>()
</script>

<template>
  <Button type="button" variant="outline" size="sm" class="h-auto whitespace-normal rounded-full"
    @click="$emit('select', prompt)">
    <slot>{{ prompt }}</slot>
  </Button>
</template>
