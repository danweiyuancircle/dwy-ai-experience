<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { Check, Copy, ChevronRight } from 'lucide-vue-next'
import { EButton, EEmpty, EInput, ESelect, useMessage } from '../src/core'
import { copyText } from '../src/kit/copy'
import api from 'virtual:eui-public-api'
import { exampleUrl } from './catalog'

const props = defineProps<{ /** 由全站搜索传入的导出名或路径。 */ initial: string }>()
const term = ref(props.initial)
watch(() => props.initial, value => { term.value = value })
const scope = ref('all')
const options = [{ label: '全部入口', value: 'all' }, ...api.map(m => ({ label: m.path, value: m.path }))]
function statement(path: string, name: string, kind: string) {
  if (kind === '样式') return "@import '" + path + "';"
  const spec = name === 'default' ? 'EUI' : (kind === '类型' ? 'type ' : '') + '{ ' + name + ' }'
  return 'import ' + spec + " from '" + path + "'"
}
const filtered = computed(() => {
  const query = term.value.trim().toLowerCase()
  return api.filter(m => scope.value === 'all' || scope.value === m.path).map(m => ({
    path: m.path,
    items: m.items.filter(item => [m.path, item.name, item.kind, item.description].join(' ').toLowerCase().includes(query)).map(item => ({ ...item, url: exampleUrl(m.path, item.name) })),
  })).filter(m => m.items.length)
})
const message = useMessage()
const copied = ref('')
async function copy(code: string) {
  try {
    await copyText(code)
    copied.value = code
    message.success('已复制导入语句')
  } catch (error) {
    if (!(error instanceof DOMException) && navigator.clipboard) throw error
    message.error('无法访问剪贴板，可选中导入语句复制')
  }
}
</script>

<template>
  <div class="flex flex-wrap items-center gap-2">
    <ESelect v-model="scope" class="w-full sm:w-72" :options="options" aria-label="选择包入口" />
    <EInput v-model="term" type="search" class="max-w-full sm:max-w-sm" aria-label="筛选 API" placeholder="查找导出名、类型或功能" />
    <span class="text-sm text-muted-foreground">{{ filtered.length }} 个入口 · {{ filtered.reduce((n, m) => n + m.items.length, 0) }} 项</span>
  </div>
  <EEmpty v-if="!filtered.length" title="没有匹配的 API">
    <EButton variant="outline" @click="scope = 'all'; term = ''">重置筛选</EButton>
  </EEmpty>
  <section v-for="m in filtered" :key="m.path" class="min-w-0 rounded-xl border">
    <h2 class="flex items-center justify-between gap-2 rounded-t-xl bg-muted/60 px-4 py-3 font-mono text-sm font-semibold">
      <span class="break-all">{{ m.path }}</span><span class="text-muted-foreground">{{ m.items.length }}</span>
    </h2>
    <div v-for="item in m.items" :key="item.name" class="flex flex-wrap items-center gap-2 border-t px-4 py-3 text-sm">
      <div class="min-w-0 flex-1">
        <div class="flex flex-wrap items-center gap-2">
          <strong class="break-all font-mono">{{ item.name }}</strong>
          <span class="text-xs text-muted-foreground">{{ item.kind }}</span>
          <a v-if="item.url" :href="item.url" class="inline-flex items-center text-xs text-primary hover:underline">示例<ChevronRight class="size-3" /></a>
        </div>
        <p v-if="item.description" class="mt-1 break-words text-muted-foreground">{{ item.description }}</p>
        <code class="mt-1 block break-all text-xs text-muted-foreground">{{ statement(m.path, item.name, item.kind) }}</code>
      </div>
      <EButton variant="ghost" size="icon-sm" :aria-label="'复制 ' + item.name" @click="copy(statement(m.path, item.name, item.kind))">
        <Check v-if="copied === statement(m.path, item.name, item.kind)" /><Copy v-else />
      </EButton>
    </div>
  </section>
</template>
