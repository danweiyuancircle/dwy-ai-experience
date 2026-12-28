<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue'
import { useEventListener, useResizeObserver, useTimeoutFn } from '@vueuse/core'
import { X } from 'lucide-vue-next'
import EButton from '../../core/EButton.vue'
import { useBlueLocale } from '../../core/locale'
import {
  PopoverAnchor,
  PopoverContent,
  PopoverPortal,
  PopoverRoot,
  PopoverTrigger,
  TooltipArrow,
  TooltipContent,
  TooltipPortal,
  TooltipProvider,
  TooltipRoot,
  TooltipTrigger,
} from 'reka-ui'
import { cn } from '@/utils/cn'
import { useEuiMobile } from '@/composables/useEuiMobile'
import type { ETooltipProps } from './types'

defineOptions({ inheritAttrs: false })
const props = withDefaults(defineProps<ETooltipProps>(), {
  lines: 1,
  emptyText: '—',
  sideOffset: 4,
  delayDuration: 0,
  disabled: false,
  trigger: 'auto',
})

const isMobile = useEuiMobile()

/** click 模式：强制 click，或 auto 且当前是手机视口 */
const useClick = computed(() => {
  if (props.trigger === 'click') return true
  if (props.trigger === 'hover') return false
  return isMobile.value
})

const contentClass = computed(() => cn(
  'bg-foreground text-background z-50 w-fit max-w-[min(400px,calc(100vw-24px))] rounded-md whitespace-pre-wrap [overflow-wrap:anywhere] select-text',
  props.overflow
    ? 'max-h-[min(50dvh,var(--reka-popover-content-available-height))] overflow-y-auto overscroll-contain p-3 text-sm leading-relaxed shadow-md'
    : 'px-3 py-1.5 text-xs',
  !props.overflow && props.class,
  props.tooltipClass,
))

const { t } = useBlueLocale()
const display = computed(() => props.content == null || props.content === '' ? props.emptyText : String(props.content))
const placeholder = computed(() => [props.emptyText, '-', '—'].includes(display.value))
const element = ref<HTMLElement>()
// 交互控件保留自己的焦点和点击，只测量插槽内实际截断的文字。
function textRef(node: unknown) {
  element.value = node instanceof HTMLElement ? node : undefined
}
const clipped = ref(false)
const state = ref<'closed' | 'preview' | 'pinned'>('closed')
const open = computed(() => state.value !== 'closed')

// 留出指针穿过触发文字和浮层之间间隙的时间。
const { start: leave, stop: stay } = useTimeoutFn(() => {
  if (state.value === 'preview') state.value = 'closed'
}, 160, { immediate: false })

function measure() {
  const el = element.value
  clipped.value = !!el && !props.disabled && !placeholder.value &&
    (el.scrollWidth > el.clientWidth || (props.lines === 2 && el.scrollHeight > el.clientHeight))
  if (!clipped.value) state.value = 'closed'
}

function preview() {
  stay()
  if (clipped.value && !open.value) state.value = 'preview'
}

function toggle(event: Event) {
  if (!clipped.value) return
  event.stopPropagation()
  state.value = state.value === 'pinned' ? 'closed' : 'pinned'
}

function onKeydown(event: KeyboardEvent) {
  if (!clipped.value || (event.key !== 'Enter' && event.key !== ' ')) return
  event.preventDefault()
  event.stopPropagation()
  if (!event.repeat) toggle(event)
}

useResizeObserver(element, measure)
useEventListener('resize', measure)
watch([display, () => props.lines, () => props.disabled, () => props.overflow, placeholder], () => {
  state.value = 'closed'
  measure()
}, { flush: 'post' })
onMounted(measure)
</script>

<template>
  <span v-if="overflow && $slots.trigger" v-bind="$attrs" data-slot="tooltip-trigger"
    :class="['block min-w-0', $props.class]" @focusin="preview" @focusout="leave"
    @pointerenter="$event.pointerType !== 'touch' && preview()" @pointerleave="leave">
    <slot name="trigger" :text-ref="textRef" />
  </span>
  <span v-else-if="overflow" ref="element" data-slot="tooltip-trigger" v-bind="$attrs"
    class="min-w-0 rounded-sm outline-none focus-visible:ring-2 focus-visible:ring-ring"
    :class="[$props.class, lines === 2 ? 'line-clamp-2 whitespace-normal [overflow-wrap:anywhere]' : 'block truncate',
      { 'text-muted-foreground': placeholder, 'cursor-pointer': clipped }]"
    :tabindex="clipped ? 0 : undefined" :role="clipped ? 'button' : undefined"
    :aria-expanded="clipped ? open : undefined" :aria-haspopup="clipped ? 'dialog' : undefined"
    :data-state="open ? 'open' : 'closed'"
    @pointerenter="$event.pointerType !== 'touch' && preview()" @pointerleave="open && leave()"
    @focus="preview" @keydown="onKeydown" @click="toggle"
  >{{ display }}</span>
  <slot v-else-if="disabled" />
  <PopoverRoot v-if="overflow ? open : useClick && !disabled" :open="overflow ? open : undefined"
    @update:open="state = 'closed'">
    <!-- 只引用已有文字，隐藏兄弟也会触发 space-y 的额外间距。 -->
    <PopoverAnchor v-if="overflow" :reference="element" as-child />
    <PopoverTrigger v-else data-slot="tooltip-trigger" as-child><slot /></PopoverTrigger>
    <PopoverPortal>
      <PopoverContent data-slot="tooltip-content" :class="contentClass"
        :side="side" :side-offset="sideOffset" :collision-padding="12"
        :aria-label="overflow ? t('全文', 'Full text') : undefined"
        @open-auto-focus.prevent @close-auto-focus.prevent
        @interact-outside="element?.contains($event.target as Node) && $event.preventDefault()"
        @pointerenter="stay" @pointerleave="leave" @click="overflow && (state = 'pinned')"
      >
        <EButton v-if="state === 'pinned'" variant="ghost" size="icon-sm" type="button"
          class="float-right -mt-1 -mr-1 ml-2 max-sm:size-11" :aria-label="t('关闭', 'Close')"
          @click.stop="state = 'closed'"><X aria-hidden="true" /></EButton>
        <slot name="content">{{ overflow ? display : content }}</slot>
      </PopoverContent>
    </PopoverPortal>
  </PopoverRoot>
  <TooltipProvider v-else-if="!overflow && !disabled" :delay-duration="delayDuration">
    <TooltipRoot>
      <TooltipTrigger data-slot="tooltip-trigger" as-child><slot /></TooltipTrigger>
      <TooltipPortal>
        <TooltipContent data-slot="tooltip-content" :side="side" :side-offset="sideOffset"
          :collision-padding="12" :class="contentClass">
          <slot name="content">{{ content }}</slot>
          <TooltipArrow class="bg-foreground fill-foreground size-2.5 translate-y-[calc(-50%_-_2px)] rotate-45 rounded-xs" />
        </TooltipContent>
      </TooltipPortal>
    </TooltipRoot>
  </TooltipProvider>
</template>
