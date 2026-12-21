<script setup lang="ts">
import type { ECodeBlockProps } from './types'
import { computed, ref, watch } from 'vue'
import { Copy, WrapText, ChevronDown } from 'lucide-vue-next'
import { EButton } from '../button'

const props = defineProps<ECodeBlockProps>()
const lines = computed(() => props.code.split('\n'))
const wrapped = ref(props.wrap)
const collapsed = ref(false)
const feedback = ref('')
watch(() => props.wrap, value => wrapped.value = value)
watch(() => props.code, () => feedback.value = '')

async function copy() {
  if (!navigator.clipboard?.writeText) {
    feedback.value = '请手动复制'
    return
  }
  try {
    await navigator.clipboard.writeText(props.code)
    feedback.value = '已复制'
  } catch (error) {
    if (!(error instanceof DOMException)) throw error
    feedback.value = '无法复制，请手动选择文本'
  }
}
</script>

<template>
  <section class="min-w-0 overflow-hidden rounded-md border bg-muted/30 text-sm">
    <header class="flex items-center gap-1 bg-muted/60 px-2 py-1">
      <EButton type="button" variant="ghost" size="sm" :aria-expanded="!collapsed" @click="collapsed = !collapsed">
        <ChevronDown :class="{ '-rotate-90': collapsed }" />{{ filename || language || '代码' }}
      </EButton>
      <span role="status" class="ml-auto text-xs">{{ feedback }}</span>
      <EButton type="button" variant="ghost" size="icon" aria-label="自动换行" :aria-pressed="!!wrapped" @click="wrapped = !wrapped"><WrapText /></EButton>
      <EButton type="button" variant="ghost" size="icon" aria-label="复制原文" @click="copy"><Copy /></EButton>
    </header>
    <pre v-show="!collapsed" tabindex="0" class="max-h-96 overflow-auto p-3" :class="{ 'whitespace-pre-wrap break-all': wrapped }"><code><template v-for="(line, i) in lines" :key="i"><component :is="highlight?.includes(i + 1) ? 'mark' : 'span'" :data-line="lineNumbers ? i + 1 : undefined" :class="{
      'before:mr-4 before:inline-block before:min-w-[3ch] before:select-none before:text-muted-foreground before:content-[attr(data-line)]': lineNumbers,
      'bg-muted font-semibold text-foreground': highlight?.includes(i + 1), 'text-destructive': diff && line.startsWith('-'), 'text-success-foreground': diff && line.startsWith('+') }"><slot name="line" :line="line" :index="i">{{ line }}</slot></component>{{ i < lines.length - 1 ? '\n' : '' }}</template></code></pre>
  </section>
</template>
