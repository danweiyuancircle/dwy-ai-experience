/**
 * ETooltip 文字提示组件类型定义
 */
import type { TooltipContentProps } from 'reka-ui'
import type { HTMLAttributes } from 'vue'

/** ETooltip Props */
export interface ETooltipProps {
  /** 省略模式下应用于文字，普通模式下应用于浮层 */
  class?: HTMLAttributes['class']
  /** 纯文本提示内容；复杂内容使用 content 插槽 */
  content?: string | number | null
  /** 直接渲染 content，只有实际截断才显示全文，链接用 #trigger="{ textRef }" 将 :ref="textRef" 绑定到截断文字，点击仍由链接处理。 */
  overflow?: boolean
  /** 省略模式的最大行数，默认单行。 */
  lines?: 1 | 2
  /** 省略模式的空值占位，不触发提示。 */
  emptyText?: string
  /** 浮层附加样式，不影响省略文字宽度。 */
  tooltipClass?: HTMLAttributes['class']
  /** 弹出方向 */
  side?: TooltipContentProps['side']
  /** 与触发器的偏移（px），默认 4 */
  sideOffset?: number
  /** 普通提示的悬停延迟（ms），默认 0 */
  delayDuration?: number
  /** 是否禁用提示 */
  disabled?: boolean
  /**
   * 普通插槽的打开方式。省略文本按实际指针类型响应悬停和点按。
   * `auto`（默认）：触屏/窄屏 click（Popover），指针 hover（Tooltip）。
   * 可强制 `hover` 或 `click`。
   */
  trigger?: 'auto' | 'hover' | 'click'
}
