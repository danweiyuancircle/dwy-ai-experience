<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { Copy } from 'lucide-vue-next'
import { EButton, ESheet, useMessage } from '../src/core'
import { copyText } from '../src/kit/copy'

const props = defineProps<{
  /** 与示例共用同一份 Vue 文件，打开抽屉时才读取源码。 */
  load: () => Promise<{ default: string }>
  /** 当前示例标题。 */
  title: string
}>()
const open = defineModel<boolean>('open')
const text = ref('')
const error = ref(false)
const message = useMessage()
onMounted(async () => {
  try {
    text.value = (await props.load()).default
      .replace(/(['"])(?:\.\.\/)+src(?:\/(core|kit|charts|motion|ai|admin\/components|admin|auth|shell)(?:\/(?:developer|interaction|progress))?)?\1/g,
        (_, quote, entry) => quote + '@dwydev/eui' + (!entry || entry === 'core' ? '' : '/' + entry) + quote)
  } catch (cause) {
    error.value = true
    console.error('示例源码加载失败', cause)
  }
})
async function copy() {
  try {
    await copyText(text.value)
    message.success('源码已复制')
  } catch (cause) {
    if (!(cause instanceof DOMException) && navigator.clipboard) throw cause
    message.error('无法访问剪贴板，可选中源码复制')
  }
}
</script>
<template>
  <ESheet v-model:open="open" :title="title + ' · Vue 源码'" class="w-full sm:max-w-3xl" aria-describedby="source-note">
    <div class="flex flex-wrap items-center justify-between gap-2 px-4">
      <p id="source-note" class="text-sm text-muted-foreground">示例依赖 EUI 主题和 EConfigProvider。相对引用指向仓库内文件。</p>
      <EButton size="sm" :disabled="!text" @click="copy"><Copy />复制源码</EButton>
    </div>
    <pre class="min-h-0 flex-1 overflow-auto bg-muted p-4 text-xs leading-6"><code>{{ error ? '源码加载失败，请重新打开。' : text }}</code></pre>
  </ESheet>
</template>
