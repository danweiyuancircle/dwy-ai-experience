import { computed, hasInjectionContext, inject, type ComputedRef, type InjectionKey } from 'vue'

/** 作用域限定在当前 Provider，独立弹层可传递同一个响应式语言引用。 */
export const blueLocaleKey: InjectionKey<ComputedRef<string>> = Symbol('blue-locale')

/** 内置英文适用于 en 及其区域变体，未配置翻译的语言保留中文文案。 */
export function useBlueLocale() {
  const locale = (hasInjectionContext() && inject(blueLocaleKey, undefined)) || computed(() => 'zh-CN')
  const english = computed(() => /^en(?:-|$)/i.test(locale.value))
  return { locale, t: (zh: string, en: string) => english.value ? en : zh }
}
