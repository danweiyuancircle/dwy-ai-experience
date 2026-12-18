import { useState } from 'react'
import { EInput } from '@dwydev/eui-react'
import { isEmail, maskEmail } from '@dwydev/eui-react/core'

export default function ECoreDemo() {
  const [email, setEmail] = useState('studio@example.org')
  return <div className="grid w-full max-w-sm gap-4 text-sm">
    <EInput type="email" aria-label="邮箱" value={email} onChange={event => setEmail(event.target.value)} />
    <output>{isEmail(email) ? maskEmail(email) : '请填写有效邮箱'}</output>
  </div>
}
