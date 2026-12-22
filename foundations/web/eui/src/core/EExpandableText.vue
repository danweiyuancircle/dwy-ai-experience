<script setup lang="ts">
import { useBlueLocale } from './locale'
import { Button } from '../ui/button'
import { ref } from 'vue'
import { useResizeObserver } from '@vueuse/core'
const { t } = useBlueLocale()
defineProps<{ text: string }>()
const expanded = ref(false)
const clipped = ref(false)
const paragraph = ref<HTMLElement>()
useResizeObserver(paragraph, ([entry]) => {
  if (!expanded.value) clipped.value = entry.target.scrollHeight > entry.target.clientHeight
})
</script>
<template>
  <div data-slot="expandable-text"><p ref="paragraph" :class="{ 'line-clamp-2': !expanded }">{{ text }}</p>
    <Button v-if="clipped" variant="link" type="button" :aria-expanded="expanded" @click="expanded = !expanded">{{ expanded ? t('收起', 'Collapse') : t('展开', 'Expand') }}</Button>
  </div>
</template>
