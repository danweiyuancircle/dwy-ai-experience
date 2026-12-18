import { useState } from 'react'
import { ETable, EPagination, EBadge } from '@dwydev/eui-react'

export default function ETableDemo() {
  const [page, setPage] = useState(1)
  const data = ['潮汐', '暮色', '林间', '朝露', '月光'].map((name, id) => ({name, id}))
  return <div className="grid w-full min-w-0 gap-4">
    <ETable rowKey="id" selectable data={data.slice((page-1)*3, page*3)}
      columns={[{key:'name',title:'版画',sortable:true}, {key:'id',title:'编号',render:row => <EBadge>FP-0{row.id+1}</EBadge>}]}/>
    <EPagination page={page} pageSize={3} total={data.length} onChange={setPage} />
  </div>
}
