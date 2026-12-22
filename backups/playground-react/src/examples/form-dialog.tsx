import { useState } from 'react'
import { EFormDialog, EButton } from '@dwydev/eui-react'

export default function EFormDialogDemo() {
  const [profile, setProfile] = useState<Record<string, string>>({name:'林悦', email:'artist@example.org'})
  const fields = [
    {name:'name', label:'姓名', required:true},
    {name:'email', label:'邮箱', type:'email' as const, required:true}
  ]
  return <div className="grid w-full max-w-sm gap-4">
    <p className="text-sm">{profile.name} · {profile.email}</p>
    <EFormDialog title="编辑资料" fields={fields} initialValues={profile} onSubmit={setProfile}
      trigger={<EButton variant="outline">在弹窗中编辑</EButton>}/>
  </div>
}
