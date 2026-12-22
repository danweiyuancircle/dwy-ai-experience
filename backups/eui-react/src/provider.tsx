import { createContext, useContext, useEffect, useState, useCallback, type ReactNode } from 'react'
import { toast } from 'sonner'
import { Toaster } from './ui/sonner'
import { TooltipProvider } from './ui/tooltip'
import { useStore } from 'zustand'
import { createPreferences, type Theme, type ThemePreset, type PreferencesState } from './preferences'

type Tone = 'success' | 'error' | 'info'
type Notify = (message: string, tone?: Tone) => void
const Notifications = createContext<Notify | null>(null)
const Preferences = createContext<PreferencesState | null>(null)

/** 在 EConfigProvider 内调用，消息由站点根节点播报。 */
export function useToast() {
  const notify = useContext(Notifications)
  if (!notify) throw Error('useToast 需要 EConfigProvider')
  return notify
}

/** 非受控主题可由站点任意后代切换。受控时由宿主决定主题。 */
export function useTheme() {
  const store = useContext(Preferences)
  if (!store) throw Error('useTheme 需要 EConfigProvider')
  return store
}

/** 每个文档根部挂载一次，浮层与页面同时继承明暗主题。 */
export function EConfigProvider({ theme, preset, onPresetChange, onThemeChange, defaultTheme = 'system', children }: {
  theme?: Theme
  /** 站点级品牌色，留空使用中性主题。 */
  preset?: ThemePreset
  /** 传入 preset 时由宿主处理切换。 */
  onPresetChange?: (preset: ThemePreset) => void
  onThemeChange?: (theme: Theme) => void
  defaultTheme?: Theme
  children: ReactNode
}) {
  const [store] = useState(() => createPreferences(theme ?? defaultTheme))
  const preference = useStore(store, state => state.theme)
  const preferredPreset = useStore(store, state => state.preset)
  const currentPreset = preset ?? preferredPreset
  const setPreset = useCallback((value: ThemePreset) => {
    if (preset === undefined) store.getState().setPreset(value)
    onPresetChange?.(value)
  }, [preset, store, onPresetChange])
  const current = theme ?? preference
  const notify = useCallback<Notify>((message, tone = 'info') => {
    toast[tone](message)
  }, [])

  const setTheme = useCallback((value: Theme) => {
    if (theme === undefined) store.getState().setTheme(value)
    onThemeChange?.(value)
  }, [theme, store, onThemeChange])
  useEffect(() => {
    if (currentPreset === 'neutral') return
    const name = 'theme-' + currentPreset
    const classes = document.documentElement.classList
    if (classes.contains(name)) return
    classes.add(name)
    return () => classes.remove(name)
  }, [currentPreset])
  useEffect(() => {
    const root = document.documentElement
    const original = root.classList.contains('dark')
    const media = current === 'system' ? window.matchMedia('(prefers-color-scheme: dark)') : null
    const apply = () => root.classList.toggle('dark', current === 'dark' || !!media?.matches)
    apply()
    media?.addEventListener('change', apply)
    return () => {
      media?.removeEventListener('change', apply)
      root.classList.toggle('dark', original)
    }
  }, [current])

  return <Preferences.Provider value={{ theme: current, setTheme, preset: currentPreset, setPreset }}>
    <Notifications.Provider value={notify}>
      <TooltipProvider>{children}</TooltipProvider>
      <Toaster theme={current} closeButton />
    </Notifications.Provider>
  </Preferences.Provider>
}
