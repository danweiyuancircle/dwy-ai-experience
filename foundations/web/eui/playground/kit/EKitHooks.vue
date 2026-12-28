<script setup lang="ts">
import { ref } from 'vue'
import { EPanel, EInput, ELabel, EBadge } from '../../src/core'
import { useDebounce, useWindowSize, useMediaQuery } from '../../src/kit'

const query = ref('周报')
const delayed = useDebounce(query, 500)
const { width, height } = useWindowSize()
const narrow = useMediaQuery('(max-width: 639px)')
</script>

<template>
  <div class="grid gap-4">
    <EPanel title="输入防抖" description="连续输入时，停止 500 毫秒后更新结果。">
      <div class="grid gap-3">
        <ELabel for="kit-debounce">搜索关键词</ELabel>
        <EInput id="kit-debounce" v-model="query" />
        <div class="grid gap-3 text-sm sm:grid-cols-2">
          <div class="min-w-0 rounded-md bg-muted p-3"><p class="text-muted-foreground">即时值</p><p class="break-all">{{ query || '空字符串' }}</p></div>
          <div class="min-w-0 rounded-md bg-muted p-3"><p class="text-muted-foreground">防抖值</p><output class="break-all">{{ delayed || '空字符串' }}</output></div>
        </div>
      </div>
    </EPanel>
    <EPanel title="窗口尺寸" description="调整窗口大小，查看 640 像素断点变化。">
      <div class="flex items-center gap-3">
        <output class="text-lg font-semibold tabular-nums">{{ width }} × {{ height }} px</output>
        <EBadge variant="secondary">{{ narrow ? '窄屏' : '常规宽度' }}</EBadge>
      </div>
    </EPanel>
  </div>
</template>
