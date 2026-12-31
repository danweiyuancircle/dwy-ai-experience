import { vi } from 'vitest'

/** 派发一次 copy 事件。jsdom 没有 ClipboardEvent 和 DataTransfer，用普通事件代替。 */
export function dispatchCopy(setData = vi.fn(), target: EventTarget = document.body) {
  const event = Object.assign(new Event('copy', { bubbles: true, cancelable: true }), { clipboardData: { setData } })
  target.dispatchEvent(event)
  return event
}

/**
 * 模拟没有 Clipboard API 的 HTTP 页面，返回记录剪贴板写入的 setData mock。
 * allowed 为 false 时模拟浏览器拒绝执行，不派发 copy 事件。用完调用 restoreClipboard。
 */
export function mockInsecureClipboard(allowed: boolean) {
  const setData = vi.fn()
  Object.defineProperty(navigator, 'clipboard', { configurable: true, writable: true, value: undefined })
  document.execCommand = vi.fn((command: string) =>
    command === 'copy' && allowed && dispatchCopy(setData, document.activeElement!).defaultPrevented)
  return setData
}

export function restoreClipboard() {
  Reflect.deleteProperty(navigator, 'clipboard')
  Reflect.deleteProperty(document, 'execCommand')
}
