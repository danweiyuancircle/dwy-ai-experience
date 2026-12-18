import { useEffect, useRef, useState, type ComponentProps } from 'react'
import { cn } from './cn'

/** 元素首次进入视口时淡入，禁用动态效果及无脚本环境保持可见。 */
export function EReveal({ className, children, ...props }: ComponentProps<'div'>) {
  const ref = useRef<HTMLDivElement>(null)
  const [waiting, setWaiting] = useState(false)
  useEffect(() => {
    if (!ref.current || !('IntersectionObserver' in window) || matchMedia('(prefers-reduced-motion: reduce)').matches) return
    if (ref.current.getBoundingClientRect().top < window.innerHeight) return
    setWaiting(true)
    const observer = new IntersectionObserver(([entry]) => {
      if (entry.isIntersecting) {
        setWaiting(false)
        observer.disconnect()
      }
    })
    observer.observe(ref.current)
    return () => observer.disconnect()
  }, [])
  return <div {...props} ref={ref} className={cn('motion-safe:transition-opacity motion-safe:duration-300', waiting && 'motion-safe:opacity-0 focus-within:opacity-100', className)}>{children}</div>
}
