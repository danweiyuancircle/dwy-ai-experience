import { createStore } from 'zustand/vanilla'

/** 每个站点实例各自持有偏好，不共享用户状态。 */
export type Theme = 'light' | 'dark' | 'system'

/** 品牌色与明暗模式独立，neutral 使用主题默认变量。 */
export type ThemePreset = 'neutral' | 'blue' | 'green' | 'rose' | 'orange' | 'violet' | 'slate'

export interface PreferencesState {
  theme: Theme
  setTheme: (theme: Theme) => void
  preset: ThemePreset
  setPreset: (preset: ThemePreset) => void
}

/** 服务端渲染时随请求创建，客户端由 Provider 持有。 */
export function createPreferences(theme: Theme) {
  return createStore<PreferencesState>(set => ({
    theme,
    preset: 'neutral',
    setPreset: preset => set({ preset }),
    setTheme: theme => set({ theme }),
  }))
}
