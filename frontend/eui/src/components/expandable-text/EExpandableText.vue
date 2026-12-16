<!-- 纯文本按行折叠，省略号和操作始终作为一个整体排版。 -->
<script setup lang="ts">
import { useResizeObserver } from '@vueuse/core'
import { onMounted, ref, watch } from 'vue'
import { useConfigProvider } from '@/composables/useConfigProvider'
import type { EExpandableTextProps } from './types'

const props = withDefaults(defineProps<EExpandableTextProps>(), { rows: 2 })
const { locale } = useConfigProvider()
const probe = ref<HTMLElement>()
const prefix = ref<string | null>(null)
const expanded = ref(false)

function measure() {
  const el = probe.value
  if (!el || !el.getBoundingClientRect().width) return
  const rows = Math.max(1, Math.floor(props.rows))
  el.textContent = '字'
  const limit = el.getBoundingClientRect().height * rows + 0.5
  el.textContent = props.text
  if (el.getBoundingClientRect().height <= limit) {
    prefix.value = null
    expanded.value = false
  } else {
    // 浏览器负责换行。按字素二分，避免拆开组合字符或按字符数猜测中英文宽度。
    const segments = new Intl.Segmenter().segment(props.text)
    const offsets = Array.from(segments, part => part.index)
    const tail = document.createElement('span')
    tail.className = 'whitespace-nowrap'
    tail.textContent = '…' + locale.value.expandText
    const node = document.createTextNode('')
    el.replaceChildren(node, tail)
    let low = 0
    let high = offsets.length
    while (low + 1 < high) {
      const mid = Math.floor((low + high) / 2)
      node.data = props.text.slice(0, offsets[mid]).trimEnd()
      if (el.getBoundingClientRect().height <= limit) low = mid
      else high = mid
    }
    prefix.value = props.text.slice(0, offsets[low]).trimEnd()
  }
  el.replaceChildren()
}

watch(() => props.text, () => { expanded.value = false })
watch(() => [props.text, props.rows, locale.value.expandText], measure, { flush: 'post' })
onMounted(() => {
  measure()
  document.fonts?.ready.then(measure)
})
useResizeObserver(probe, measure)
</script>

<template>
  <div data-slot="expandable-text" class="min-w-0">
    <div class="relative whitespace-pre-line [overflow-wrap:anywhere]">
      <span ref="probe" aria-hidden="true" class="invisible absolute inset-x-0 top-0 pointer-events-none" />
      <span>{{ expanded || prefix === null ? text : prefix }}</span><span v-if="prefix !== null" class="whitespace-nowrap"><span v-if="!expanded">…</span><button
        type="button"
        class="cursor-pointer text-primary hover:underline focus-visible:outline-2 focus-visible:outline-ring"
        :aria-expanded="expanded"
        @click="expanded = !expanded"
      >{{ expanded ? locale.collapseText : locale.expandText }}</button></span>
    </div>
  </div>
</template>
