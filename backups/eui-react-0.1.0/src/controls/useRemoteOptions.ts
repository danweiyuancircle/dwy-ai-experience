import { useEffect, useState } from 'react'
import type { EOption } from './inputs'

type Result<V extends string | number> = { query: string; items: readonly EOption<V>[]; error?: boolean }

/** 关闭或重新输入时取消计时和请求，即使加载方忽略 signal 也不接收过期结果。 */
export function useRemoteOptions<V extends string | number>(query: string | undefined,
  load?: (query: string, signal: AbortSignal) => Promise<readonly EOption<V>[]>) {
  const [result, setResult] = useState<Result<V>>()
  useEffect(() => {
    setResult(undefined)
    if (query === undefined || !load) return
    const controller = new AbortController()
    const timer = setTimeout(async () => {
      try {
        const items = await load(query, controller.signal)
        if (!controller.signal.aborted) setResult({ query, items })
      } catch {
        if (!controller.signal.aborted) setResult({ query, items: [], error: true })
      }
    }, 250)
    return () => {
      clearTimeout(timer)
      controller.abort()
    }
  }, [query, load])
  return result?.query === query ? result : undefined
}
