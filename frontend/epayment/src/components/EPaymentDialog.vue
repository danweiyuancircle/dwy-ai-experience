<!-- 关闭只退出付款窗口，取消订单由“我的订单”的显式操作发起。 -->
<script setup lang="ts">
import { EButton, EDialog } from '@dwydev/eui'
import { X } from 'lucide-vue-next'

defineProps<{
  /** 由宿主管理开关，提交订单期间可拒绝关闭请求。 */
  open: boolean
  /** 当前确认或支付步骤的标题。 */
  title: string
  /** 内容区附加 class。订阅确认用来覆盖默认 sm:max-w-lg，单商品订单不传。 */
  contentClass?: string
}>()
const emit = defineEmits<{ 'update:open': [value: boolean] }>()
</script>

<template>
  <EDialog :open="open" :title="title" :class="contentClass" :show-close="false" @update:open="emit('update:open', $event)">
    <EButton type="button" variant="ghost" size="icon" aria-label="关闭支付窗口"
      class="absolute right-4 top-4"
      @click="emit('update:open', false)"><X class="size-4" /></EButton>
    <slot />
  </EDialog>
</template>
