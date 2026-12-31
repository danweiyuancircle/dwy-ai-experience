/**
 * 剪贴板操作
 * useClipboard 直接再导出 @vueuse/core 的实现：SSR-safe、isSupported 为 ComputedRef，execCommand fallback 需显式传 legacy: true
 * copyText 用于一次性复制，没有 Clipboard API 时自动改用 execCommand
 */
export { useClipboard } from '@vueuse/core'

export * from './core'
