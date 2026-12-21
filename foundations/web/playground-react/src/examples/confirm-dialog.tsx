import { useState } from 'react'
import { EButton, EConfirmDialog } from '@dwydev/eui-react'

export default function EConfirmDialogDemo() {
  const [hidden, setHidden] = useState(false)
  return <div>
    {hidden ? <EButton onClick={() => setHidden(false)}>恢复作品</EButton> :
      <EConfirmDialog title="隐藏作品？" description="仅影响本次预览。" onConfirm={() => setHidden(true)}
        trigger={<EButton variant="destructive">隐藏作品</EButton>} />}
  </div>
}
