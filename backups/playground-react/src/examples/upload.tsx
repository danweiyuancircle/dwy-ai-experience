import { useState } from 'react'
import { EUpload } from '@dwydev/eui-react'

export default function EUploadDemo() {
  const [files, setFiles] = useState<File[]>([])
  return <div className="grid gap-3 text-sm">
    <p>选择图片，每个文件不超过 5 MB</p>
    <EUpload multiple accept="image/*" maxSize={5*1024*1024} onChange={setFiles}/>
    <p aria-live="polite">{files.map(file => file.name).join('、')}</p>
  </div>
}
