/**
 * localStorage 读写封装
 * useStorage 直接再导出 @vueuse/core 的实现：自动 JSON 序列化、跨标签页同步、SSR-safe
 * 静态 storage 对象保留用于非组件场景，内部走原生 localStorage + JSON
 */
export { useStorage } from '@vueuse/core'

export * from './core'
