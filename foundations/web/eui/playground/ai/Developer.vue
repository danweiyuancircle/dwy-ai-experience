<script setup lang="ts">
import { ref } from 'vue'
import { useIntervalFn } from '@vueuse/core'
import { EButton } from '../../src/core'
import { EAICheckpoint, EAIFileTree, EAIStackTrace, EAITerminal, EAITestResults, EAITool } from '../../src/ai/developer'

/** 只展示所选组件。命令、文件与测试数据均为本地示例。 */
defineProps<{ name: string }>()

const selected = ref('src/Panel.vue')
const restored = ref(false)
const files = [
  { name: 'src', path: 'src', children: [
    { name: 'Panel.vue', path: 'src/Panel.vue' },
    { name: 'main.ts', path: 'src/main.ts' },
  ] },
  { name: 'README.md', path: 'README.md' },
]
const suites = [
  { name: 'Panel.test.ts', tests: [{ name: '展示标题' }, { name: '保存内容', error: 'Expected: 200\nReceived: 400' }] },
  { name: 'Draft.test.ts', tests: [{ name: '恢复草稿' }] },
]
const lines = ['启动构建', '转换 48 个模块', '生成静态文件', '构建完成']
const count = ref(lines.length)
const { isActive, pause, resume } = useIntervalFn(() => {
  count.value++
  if (count.value === lines.length) pause()
}, 650, { immediate: false })

function replay() {
  count.value = 1
  resume()
}
</script>

<template>
  <div class="mx-auto flex max-w-2xl flex-col gap-4">
    <template v-if="name === 'EAITerminal'">
      <EAITerminal command="pnpm build" :output="lines.slice(0, count).join('\n')" :exit-code="isActive ? undefined : 0" />
      <EButton class="self-start" type="button" variant="outline" size="sm" :disabled="isActive" @click="replay">
        {{ isActive ? '模拟运行中' : '重放终端输出' }}
      </EButton>
    </template>
    <template v-else-if="name === 'EAIFileTree'">
      <EAIFileTree :nodes="files" :selected="selected" @select="selected = $event" />
      <p class="text-sm text-muted-foreground" role="status">已选择 {{ selected }}</p>
    </template>
    <EAIStackTrace v-else-if="name === 'EAIStackTrace'" error="TypeError · 无法读取标题"
      :frames="['at formatTitle (src/Panel.vue:18:12)', 'at render (src/Panel.vue:31:8)', 'at mount (src/main.ts:6:3)']" />
    <EAITestResults v-else-if="name === 'EAITestResults'" :suites="suites" />
    <template v-else-if="name === 'EAITool'">
      <EAITool name="readFile" status="done" input="src/Panel.vue" output="已读取 42 行" />
      <EAITool name="readFile" status="error" input="src/Dialog.vue" output="文件不存在" />
      <EAITool name="writeFile" status="denied" input="src/Panel.vue" />
    </template>
    <template v-else-if="name === 'EAICheckpoint'">
      <p>已保存面板初稿。</p>
      <EAICheckpoint label="面板初稿" :disabled="restored" @restore="restored = true" />
      <p role="status">{{ restored ? '已恢复初稿，后续修改已撤销。' : '新增搜索框与工具栏。' }}</p>
      <EButton v-if="restored" type="button" variant="outline" size="sm" class="self-start" @click="restored = false">重置示例</EButton>
    </template>
  </div>
</template>
