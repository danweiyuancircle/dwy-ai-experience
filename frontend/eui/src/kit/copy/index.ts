/**
 * 剪贴板操作
 * useClipboard 直接再导出 @vueuse/core 的实现：内置 execCommand fallback、SSR-safe、isSupported 为 ComputedRef
 * copyText 是一行薄封装，用于非组件场景一次性复制
 */
export { useClipboard } from '@vueuse/core'

export * from './core'
