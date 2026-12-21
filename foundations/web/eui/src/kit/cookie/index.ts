/**
 * Cookie 读写封装
 * 基于 js-cookie；对外的选项契约由 ekit 自行定义，屏蔽底层库类型（方便以后替换）
 * 支持 JSON 自动序列化/反序列化和 Vue 响应式包装
 * 业务不直接用 document.cookie 或 js-cookie，统一走本模块保证序列化一致
 */
import { ref, watch } from 'vue'
import type { Ref } from 'vue'
import { cookie } from './core'
export * from './core'

/**
 * 响应式 cookie composable，值变化时自动同步到 cookie
 * 设为 null/undefined 会自动删除 cookie
 * @param key cookie 键名
 * @param defaultValue cookie 不存在时的默认值
 * @returns 与 cookie 双向绑定的 ref
 */
export function useCookie<T = string>(key: string, defaultValue?: T): Ref<T | undefined> {
  const data = ref<T | undefined>(cookie.get<T>(key) ?? defaultValue) as Ref<T | undefined>

  watch(data, (val) => {
    if (val === undefined || val === null) {
      cookie.remove(key)
    } else {
      cookie.set(key, val)
    }
  }, { deep: true })

  return data
}
