<script setup lang="ts">
import { X } from 'lucide-vue-next'
import { EButton, EDialog } from '../../core/index'
import { useBlueLocale } from '../../core/locale'
const { t } = useBlueLocale()

/** 受控窗口，关闭只通知宿主，不取消订单。contentClass 用于定制多商品订单宽度。 */
defineProps<{open:boolean; title:string; contentClass?:string}>()
const emit = defineEmits<{'update:open':[open:boolean]}>()
</script>
<template>
  <EDialog :open="open" :title="title" :class="contentClass" :show-close="false" @update:open="emit('update:open',$event)">
    <EButton type="button" variant="ghost" size="icon" :aria-label="t('关闭支付窗口', 'Close payment window')" class="absolute top-3 right-3" @click="emit('update:open',false)">
      <X aria-hidden="true" />
    </EButton>
    <slot />
  </EDialog>
</template>
