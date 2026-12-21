import { useState } from 'react'
import { ENumberField } from '@dwydev/eui-react'

export default function ENumberFieldDemo() {
  const [quantity, setQuantity] = useState<number | undefined>(1)
  return <ENumberField aria-label="订购份数" min={1} max={5} value={quantity} onChange={setQuantity} />
}
