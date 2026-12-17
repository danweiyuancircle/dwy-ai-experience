<script setup lang="ts">
import DocPage from '../../components/DocPage.vue'

import { ref } from 'vue'
import { useCountdown, useDebounce, useWindowSize } from '@dwydev/eui/kit'
const { remaining, start, stop } = useCountdown(0)
const keyword = ref('')
const delayed = useDebounce(keyword, 300)
const { width, height } = useWindowSize()

const content = `
## hooks — Vue Composables

### useCountdown(initial)

EKit 0.11.0 起支持。验证码按钮使用 useCountdown(0)，发送成功后调用 start(60)。remaining 是剩余秒数，stop() 恢复初值。离开组件后自动停止。

\`\`\`ts
import { useDebounce, useClickOutside, useEventListener } from '@dwydev/eui/kit'
\`\`\`

### useDebounce(value, delay?)

\`\`\`ts
const search = ref('')
const debouncedSearch = useDebounce(search, 300) // 默认 300ms
\`\`\`

返回防抖后的 \`Ref<T>\`，仅在源值停止变化 delay 毫秒后更新。

### useClickOutside(target, handler)

\`\`\`ts
const popoverRef = ref<HTMLElement | null>(null)
useClickOutside(popoverRef, () => { isOpen.value = false })
\`\`\`

点击 target 元素外部时触发 handler。自动在 onMounted/onBeforeUnmount 绑定/解绑。

### useEventListener(target, event, handler, options?)

\`\`\`ts
useEventListener(window, 'resize', onResize)
useEventListener(elementRef, 'scroll', onScroll, { passive: true })
\`\`\`

target 可以是 \`EventTarget\` 或 \`Ref<EventTarget>\`。自动在 onMounted/onBeforeUnmount 绑定/解绑。
`
</script>

<template>
  <ECard title="验证码倒计时">
    <div class="flex items-center gap-2">
      <EButton :disabled="remaining > 0" @click="start(10)">{{ remaining ? remaining + ' 秒后重试' : '开始 10 秒倒计时' }}</EButton>
      <EButton variant="outline" :disabled="!remaining" @click="stop()">重置</EButton>
    </div>
  </ECard>
  <ECard title="防抖与窗口尺寸">
    <EInput v-model="keyword" aria-label="防抖输入" placeholder="连续输入，停顿 300ms 后更新" />
    <ETypography variant="muted" class="mt-3 break-all">输出 {{ delayed }} · 视口 {{ width }} × {{ height }}</ETypography>
  </ECard>
  <ETypography>useFormPersist(key, initialValue, options) 返回 form、reset 和 clear，默认使用会话存储。DEFAULT_SENSITIVE_FIELDS 是默认排除列表，业务敏感字段通过 exclude 追加。</ETypography>
  <ETypography>useThrottle 限制更新频率，useMediaQuery 匹配媒体条件，useIntersectionObserver 和 useResizeObserver 观察元素可见性与尺寸。</ETypography>
  <DocPage :content="content" />
</template>
