<script setup lang="ts">
import {
  MessageScroller, MessageScrollerButton, MessageScrollerContent,
  MessageScrollerProvider, MessageScrollerViewport,
} from '../ui/message-scroller'

defineOptions({ inheritAttrs: false })
/** 父容器提供高度。默认跟随新消息，用户上滚后可手动返回末尾。 */
withDefaults(defineProps<{ autoScroll?: boolean }>(), { autoScroll: true })
</script>

<template>
  <MessageScrollerProvider :auto-scroll="autoScroll">
    <MessageScroller v-bind="$attrs">
      <MessageScrollerViewport aria-label="消息列表">
        <MessageScrollerContent><slot /></MessageScrollerContent>
      </MessageScrollerViewport>
      <MessageScrollerButton type="button" aria-label="回到最新消息" />
    </MessageScroller>
  </MessageScrollerProvider>
</template>
