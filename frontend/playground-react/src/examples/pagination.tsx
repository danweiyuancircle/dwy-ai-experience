import { useState } from 'react'
import { EPagination } from '@dwydev/eui-react'

export default function EPaginationDemo() {
  const [page, setPage] = useState(1)
  return <EPagination page={page} pageSize={10} total={85} onChange={setPage} />
}
