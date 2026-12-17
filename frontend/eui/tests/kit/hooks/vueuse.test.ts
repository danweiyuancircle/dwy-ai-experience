import { describe, it, expect, vi } from 'vitest'
import { effectScope, isRef } from 'vue'
import {
  useCountdown,
  useThrottle,
  useWindowSize,
  useMediaQuery,
  useIntersectionObserver,
  useResizeObserver,
} from '@/kit/hooks/vueuse'

describe('vueuse re-exports', () => {
  it('验证码倒计时重启不叠加，停止恢复初值，作用域退出停止计时', () => {
    vi.useFakeTimers()
    const scope = effectScope()
    try {
      const timer = scope.run(() => useCountdown(0))!
      expect(timer.remaining.value).toBe(0)
      timer.start(60)
      timer.start(60)
      vi.advanceTimersByTime(1000)
      expect(timer.remaining.value).toBe(59)
      timer.stop()
      expect(timer.remaining.value).toBe(0)
      timer.start(2)
      scope.stop()
      vi.advanceTimersByTime(1000)
      expect(timer.remaining.value).toBe(2)
    } finally {
      scope.stop()
      vi.useRealTimers()
    }
  })

  it('useWindowSize returns width and height refs', () => {
    const { width, height } = useWindowSize()
    expect(isRef(width)).toBe(true)
    expect(isRef(height)).toBe(true)
  })

  it('useMediaQuery returns a boolean ref', () => {
    const result = useMediaQuery('(min-width: 768px)')
    expect(isRef(result)).toBe(true)
    expect(typeof result.value).toBe('boolean')
  })

  it('useThrottle is a function', () => {
    expect(typeof useThrottle).toBe('function')
  })

  it('useIntersectionObserver is a function', () => {
    expect(typeof useIntersectionObserver).toBe('function')
  })

  it('useResizeObserver is a function', () => {
    expect(typeof useResizeObserver).toBe('function')
  })
})
