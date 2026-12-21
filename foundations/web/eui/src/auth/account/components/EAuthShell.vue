<!--
  EAuthShell 认证页通用外壳
  顶栏 logo + 纯色 bg-background 居中槽 + 可选版权页脚。
  无业务 API，供登录/注册/重置及后续认证相关页复用；主色走 EUI primary token，与全站入口一致。
  本项目仅亮色，不提供暗色切换入口。
-->
<script setup lang="ts">
import { EButton } from '../../../index'
import { computed } from 'vue'
import { useRouter } from 'vue-router'

const props = withDefaults(
  defineProps<{
    /** 品牌名，用于 logo alt 与默认版权文案 */
    brandName: string
    /** Logo 图片地址，默认走 apps public 的全宽 logo */
    logoSrc: string
    /** 点击 logo 跳转路径，默认首页 */
    homePath?: string
    /** 是否显示页脚版权，默认 true */
    showCopyright?: boolean
    /** 自定义版权文案；不传则用「© {brandName}」 */
    copyrightText?: string
  }>(),
  {

    homePath: '/',
    showCopyright: true,
  },
)

const router = useRouter()

/** 页脚展示文案 */
const footerText = computed(() => props.copyrightText ?? `© ${props.brandName}`)

/**
 * 回到品牌首页（或调用方指定的 homePath）
 */
function handleGoHome() {
  router.push(props.homePath)
}
</script>

<template>
  <div class="flex min-h-screen w-full min-w-0 flex-col bg-background">
    <header class="flex h-14 shrink-0 items-center border-b border-border px-4 md:px-6">
      <EButton
        type="button"
        variant="ghost"
        class="h-auto gap-2 bg-transparent p-0"
        :aria-label="brandName"
        @click="handleGoHome"
      >
        <img :src="logoSrc" :alt="brandName" class="h-8 w-8 md:hidden" />
        <img :src="logoSrc" :alt="brandName" class="hidden h-8 w-auto md:block" />
      </EButton>
    </header>

    <main class="flex w-full min-w-0 flex-1 flex-col items-stretch justify-center px-4 py-12">
      <!-- 440：宽屏阅读宽；items-stretch + min-w-0 让窄屏按视口收缩，不用 overflow 裁字 -->
      <div class="mx-auto w-full min-w-0 max-w-[440px]">
        <div v-if="$slots.above" class="mb-4">
          <slot name="above" />
        </div>
        <slot />
      </div>
    </main>

    <footer v-if="showCopyright" class="shrink-0 py-4 text-center text-xs text-muted-foreground">
      {{ footerText }}
    </footer>
  </div>
</template>
