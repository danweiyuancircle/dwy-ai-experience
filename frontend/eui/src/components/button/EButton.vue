<!--
  EButton 按钮组件
  基于 reka-ui Primitive 封装，支持 variant / size / loading / disabled
  loading 态下自动禁用点击并展示旋转图标
-->
<script setup lang="ts">
import { computed } from 'vue'
import { useConfigProvider } from '@/composables/useConfigProvider'
import { Primitive } from 'reka-ui'
import { LoaderCircle } from 'lucide-vue-next'
import { cn } from '@/utils/cn'
import { buttonVariants } from './types'
import type { EButtonProps } from './types'

const props = withDefaults(defineProps<EButtonProps>(), {
  as: 'button',
  disabled: false,
  loading: false,
})
const { size: globalSize } = useConfigProvider()
const resolvedSize = computed(() => props.size === undefined ? globalSize.value : props.size)
</script>

<template>
  <Primitive
    data-slot="button"
    :data-variant="variant"
    :data-size="resolvedSize"
    :as="as"
    :as-child="asChild"
    :disabled="disabled || loading"
    :class="cn(buttonVariants({ variant, size: resolvedSize }), props.class)"
  >
    <LoaderCircle v-if="loading" class="size-4 animate-spin" aria-hidden="true" />
    <slot />
  </Primitive>
</template>
