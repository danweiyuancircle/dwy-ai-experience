import { useState } from 'react'

export interface Selection<T> {
  value?: T
  defaultValue?: T
  onChange?: (value: T) => void
}

export function useSelection<T>(props: Selection<T>) {
  const [internal, setInternal] = useState(props.defaultValue)
  const controlled = 'value' in props
  return [controlled ? props.value : internal, (next: T) => {
    if (!controlled) setInternal(next)
    props.onChange?.(next)
  }] as const
}
