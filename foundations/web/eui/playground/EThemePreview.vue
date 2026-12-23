<script setup lang="ts">
import { ref } from 'vue'
import { EButton, EDialog, EInput, EPanel } from '../src/core'

/** 直接继承 Playground 根节点的配色和明暗模式。 */
defineProps<{ section: 'theme' | 'typography' | 'spacing' }>()
const dialog = ref(false)

const palettes = [
  { title: '语义色', tokens: [
    'primary', 'primary-foreground', 'secondary', 'secondary-foreground',
    'background', 'foreground', 'card', 'card-foreground',
    'muted', 'muted-foreground', 'accent', 'accent-foreground',
    'popover', 'popover-foreground', 'destructive', 'border', 'input', 'ring',
  ] },
  { title: '图表', tokens: ['chart-1', 'chart-2', 'chart-3', 'chart-4', 'chart-5'] },
  { title: '侧边栏', tokens: [
    'sidebar', 'sidebar-foreground', 'sidebar-primary', 'sidebar-primary-foreground',
    'sidebar-accent', 'sidebar-accent-foreground', 'sidebar-border', 'sidebar-ring',
  ] },
]
const typography = [
  ['页面标题', 'text-2xl font-semibold tracking-tight'],
  ['区块标题', 'text-base font-semibold leading-none'],
  ['正文内容', 'text-sm'],
  ['操作标签', 'text-sm font-medium'],
  ['辅助说明', 'text-sm text-muted-foreground'],
  ['次要信息', 'text-xs text-muted-foreground'],
  ['@dwydev/eui', 'font-mono text-sm'],
]
</script>

<template>
  <div class="grid min-w-0 gap-4">
    <template v-if="section === 'theme'">
      <EPanel title="组件效果" description="切换右上角的配色和明暗模式，查看控件、焦点和浮层的变化。">
        <div class="flex flex-wrap items-center gap-2">
          <EInput class="sm:max-w-56" aria-label="输入框预览" placeholder="输入文字预览焦点样式" />
          <EButton as-child><a href="#/play/components/EButton">按钮</a></EButton>
          <EButton variant="outline" @click="dialog = true">打开对话框</EButton>
          <EButton as-child variant="ghost"><a href="#/play/components">全部基础组件</a></EButton>
        </div>
        <EDialog v-model:open="dialog" title="对话框预览" description="浮层与页面共用当前主题。">
          <template #footer><EButton @click="dialog = false">关闭</EButton></template>
        </EDialog>
      </EPanel>
      <EPanel v-for="palette in palettes" :key="palette.title" :title="palette.title">
        <ul class="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
          <li v-for="token in palette.tokens" :key="token" class="flex min-w-0 items-center gap-3">
            <span class="size-10 shrink-0 rounded-md border" :style="{ backgroundColor: 'var(--' + token + ')' }" />
            <code class="text-xs wrap-anywhere">--{{ token }}</code>
          </li>
        </ul>
      </EPanel>
    </template>
    <EPanel v-else-if="section === 'typography'" title="文字层级">
      <div class="divide-y">
        <div v-for="[label, style] in typography" :key="label" class="flex flex-wrap items-center justify-between gap-2 py-4">
          <span :class="style">{{ label }}</span>
          <code class="text-xs text-muted-foreground">{{ style }}</code>
        </div>
      </div>
    </EPanel>
    <template v-else>
      <EPanel title="间距" description="以 4 px 为基准，色块宽度对应实际间距。">
        <div v-for="size in [1, 2, 3, 4, 5, 6, 8, 10, 12, 16]" :key="size" class="flex items-center gap-4 py-2">
          <code class="w-14 text-xs">gap-{{ size }}</code>
          <span class="w-12 text-sm tabular-nums text-muted-foreground">{{ size * 4 }} px</span>
          <span class="h-4 bg-primary" :style="{ width: 'calc(var(--spacing) * ' + size + ')' }" />
        </div>
      </EPanel>
      <EPanel title="圆角" description="由主题变量 --radius 派生。">
        <div class="grid grid-cols-2 gap-4 md:grid-cols-4">
          <div v-for="radius in ['rounded-sm', 'rounded-md', 'rounded-lg', 'rounded-xl']" :key="radius" class="space-y-2">
            <div class="h-20 border bg-muted" :class="radius" />
            <code class="text-xs">{{ radius }}</code>
          </div>
        </div>
      </EPanel>
    </template>
  </div>
</template>
