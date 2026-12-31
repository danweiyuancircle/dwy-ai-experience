import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest'
import { copyText, useClipboard } from '@/kit/copy'
import { dispatchCopy, mockInsecureClipboard, restoreClipboard } from '../../helpers/mock-clipboard'

const writeTextMock = vi.fn().mockResolvedValue(undefined)

describe('copyText', () => {
  beforeEach(() => {
    Object.assign(navigator, {
      clipboard: { writeText: writeTextMock },
    })
    writeTextMock.mockClear()
  })

  it('calls navigator.clipboard.writeText with the given text', async () => {
    await copyText('hello')
    expect(writeTextMock).toHaveBeenCalledWith('hello')
  })

  it('rethrows Clipboard API errors without falling back', async () => {
    const denied = new DOMException('denied', 'NotAllowedError')
    writeTextMock.mockRejectedValueOnce(denied)
    document.execCommand = vi.fn(() => true)
    await expect(copyText('hello')).rejects.toBe(denied)
    expect(document.execCommand).not.toHaveBeenCalled()
    restoreClipboard()
  })
})

describe('copyText without Clipboard API', () => {
  afterEach(() => {
    restoreClipboard()
    document.body.replaceChildren()
  })

  it('writes the exact text through execCommand', async () => {
    const setData = mockInsecureClipboard(true)
    await copyText('  line1\r\n\tline2 ')
    expect(document.execCommand).toHaveBeenCalledWith('copy')
    expect(setData).toHaveBeenCalledExactlyOnceWith('text/plain', '  line1\r\n\tline2 ')
  })

  it('resolves when WebKit reports false after the copy event was handled', async () => {
    const setData = mockInsecureClipboard(true)
    document.execCommand = vi.fn(() => {
      dispatchCopy(setData)
      return false
    })
    await expect(copyText('hello')).resolves.toBeUndefined()
    expect(setData).toHaveBeenCalledWith('text/plain', 'hello')
  })

  it('keeps focus and ignores copy handlers on the focused element', async () => {
    const setData = mockInsecureClipboard(true)
    const field = document.createElement('input')
    document.body.append(field)
    field.focus()
    field.addEventListener('copy', (event) => {
      event.stopPropagation()
      setData('text/plain', 'overridden')
    })
    await copyText('hello')
    expect(setData).toHaveBeenCalledExactlyOnceWith('text/plain', 'hello')
    expect(document.activeElement).toBe(field)
  })

  it.each([
    [true, true],
    [true, false],
    [false, true],
  ])('retries without the password field selection and restores state (focused: %s, allowed: %s)', async (focused, allowed) => {
    const setData = mockInsecureClipboard(allowed)
    const box = document.createElement('div')
    const field = document.createElement('input')
    const button = document.createElement('button')
    field.type = 'password'
    box.append(field)
    document.body.append(box, button)
    const active = focused ? field : button
    active.focus()
    const selection = document.getSelection()!
    selection.selectAllChildren(box)
    // 浏览器在焦点或残留选区位于密码框时拒绝执行 copy。
    document.execCommand = vi.fn(() =>
      allowed && document.activeElement !== field && selection.rangeCount === 0 && dispatchCopy(setData).defaultPrevented)
    const result = await copyText('hello').then(() => true, () => false)
    expect(result).toBe(allowed)
    expect(document.activeElement).toBe(active)
    expect(selection.rangeCount).toBe(1)
  })

  it('does not disturb a focused text field when copying is refused', async () => {
    mockInsecureClipboard(false)
    const field = document.createElement('input')
    field.value = 'hello'
    document.body.append(field)
    field.focus()
    field.setSelectionRange(1, 3)
    const clear = vi.spyOn(document.getSelection()!, 'removeAllRanges')
    await expect(copyText('hello')).rejects.toBeInstanceOf(DOMException)
    expect(clear).not.toHaveBeenCalled()
    clear.mockRestore()
  })

  it('rejects with a DOMException when the browser refuses to copy', async () => {
    mockInsecureClipboard(false)
    const error = await copyText('hello').catch(e => e)
    expect(error).toBeInstanceOf(DOMException)
    expect(error.name).toBe('NotAllowedError')
  })

  it.each([true, false])('does not affect later manual copies (allowed: %s)', async (allowed) => {
    mockInsecureClipboard(allowed)
    await copyText('secret').catch(() => {})
    const setData = vi.fn()
    expect(dispatchCopy(setData).defaultPrevented).toBe(false)
    expect(setData).not.toHaveBeenCalled()
  })
})

// useClipboard 行为由 @vueuse/core 保证，此处只做再导出的冒烟测试
describe('useClipboard (re-exported from @vueuse/core)', () => {
  it('is a function', () => {
    expect(typeof useClipboard).toBe('function')
  })

  it('returns { text, copy, copied, isSupported } with ref-like isSupported', () => {
    const result = useClipboard()
    expect(result).toHaveProperty('text')
    expect(result).toHaveProperty('copy')
    expect(result).toHaveProperty('copied')
    expect(result).toHaveProperty('isSupported')
    expect(result.isSupported).toHaveProperty('value')
    expect(typeof result.copy).toBe('function')
  })
})
