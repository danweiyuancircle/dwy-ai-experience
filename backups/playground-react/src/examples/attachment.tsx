import { useState } from 'react'
import { EAttachment, EButton, EWatermark } from '@dwydev/eui-react'

export default function EAttachmentDemo() {
  const file = { id:'1', name:'版画说明.txt' }
  const [visible, setVisible] = useState(true)
  const [preview, setPreview] = useState(false)
  const text = '潮汐 · 限量 120 幅 · 艺术微喷'
  return <div className="grid w-full max-w-md gap-4">
    {visible ? <EAttachment files={[file]} onPreview={() => setPreview(true)}
      onDownload={() => {
        const link = document.createElement('a')
        link.download = file.name
        link.href = 'data:text/plain;charset=utf-8,' + encodeURIComponent(text)
        link.click()
      }}
      onRemove={() => { setVisible(false); setPreview(false) }}/> :
      <EButton onClick={() => setVisible(true)}>恢复附件</EButton>}
    {preview && <EWatermark content="Folio Press"><p className="py-20 text-center">{text}</p></EWatermark>}
  </div>
}
