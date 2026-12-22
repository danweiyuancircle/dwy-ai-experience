<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue'
import { useEventListener, useResizeObserver } from '@vueuse/core'
import ETooltip from '../../core/ETooltip.vue'
defineOptions({ inheritAttrs: false, components: { ETooltip } })
/** 仅在正文溢出时启用可聚焦的提示，tooltipClass 限制浮层尺寸。 */
const props = withDefaults(defineProps<{ text?: string | number | null; emptyText?: string; tooltipClass?: string }>(), { emptyText: '—' })
const display = computed(() => props.text == null || props.text === '' ? props.emptyText : String(props.text))
const element = ref<HTMLElement>()
const clipped = ref(false)
function measure() {
  const el = element.value
  clipped.value = !!el && ![props.emptyText, '-', '—'].includes(display.value) && el.scrollWidth > el.clientWidth
}
useResizeObserver(element, measure)
useEventListener('resize', measure)
watch(display, measure, { flush: 'post' })
onMounted(measure)
</script>
<template>
  <ETooltip :disabled="!clipped" :content="display" :class="tooltipClass">
    <span ref="element" class="block min-w-0 truncate" v-bind="$attrs" :tabindex="clipped ? 0 : undefined"
      @click="clipped && $event.stopPropagation()">{{ display }}</span>
  </ETooltip>
</template>
