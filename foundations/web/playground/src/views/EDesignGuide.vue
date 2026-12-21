<script setup lang="ts">
import EDocPage from '../components/DocPage.vue'
import guide from '../../../../docs/eui-design-guide.md?raw'
import { useTheme, useEuiMobile } from '@dwydev/eui'
const { colorTheme, isDark } = useTheme()
const mobile = useEuiMobile()
</script>

<template>
  <ECard title="当前主题" description="用顶栏色板和明暗开关预览，布局与主题独立。">
    <div class="flex flex-wrap items-center gap-3">
      <EButton>主要操作</EButton><EButton variant="outline">次要操作</EButton>
      <EBadge variant="secondary">{{ colorTheme }}</EBadge>
      <ETypography variant="muted">{{ isDark ? '深色' : '浅色' }} · {{ mobile ? '窄屏' : '常规' }}</ETypography>
    </div>
    <ETypography class="mt-4" variant="muted">根节点使用 EConfigProvider，useTheme 管理主题，useEuiMobile 读取布局断点。</ETypography>
  </ECard>
  <EDocPage :content="guide" />
</template>
