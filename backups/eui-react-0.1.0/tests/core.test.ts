import { expect, it, vi } from 'vitest'
import { maskEmail, isEmail, formatFileSize, stringify, parse, createRequest, storage, cookie } from '../src/core'
import { createPreferences } from '../src/preferences'

it('uses existing contracts for the second site', () => {
  expect(isEmail('test@example.org')).toBe(true)
  expect(maskEmail('test@example.org')).not.toContain('test@')
  expect(formatFileSize(1024)).toContain('KB')
  expect(parse(stringify({ q: '你好' }))).toEqual({ q: '你好' })
  expect(createRequest().get).toBeTypeOf('function')
  // Node 26 的全局 localStorage 不一定指向 jsdom 窗口。
  const frame = document.body.appendChild(document.createElement('iframe'))
  vi.stubGlobal('localStorage', frame.contentWindow!.localStorage)
  try {
    storage.set('page', 2)
    expect(storage.get('page')).toBe(2)
  } finally {
    vi.unstubAllGlobals()
    frame.remove()
  }
  cookie.set('color', 'dark')
  expect(cookie.get('color')).toBe('dark')
})

it('isolates concurrent website preferences', () => {
  const a = createPreferences('system')
  const b = createPreferences('light')
  a.getState().setPreset('blue')
  a.getState().setTheme('dark')
  expect(a.getState().preset).toBe('blue')
  expect(b.getState().preset).toBe('neutral')
  a.getState().setPreset('neutral')
  expect(a.getState().theme).toBe('dark')
  expect(b.getState().theme).toBe('light')
})
