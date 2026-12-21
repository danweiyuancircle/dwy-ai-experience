import { useState } from 'react'
import { EForm } from '@dwydev/eui-react'

export default function EFormDemo() {
  const [profile, setProfile] = useState<Record<string, string>>({name:'林悦', email:'artist@example.org'})
  const fields = [
    {name:'name', label:'姓名', required:true},
    {name:'email', label:'邮箱', type:'email' as const, required:true}
  ]
  return <div className="grid w-full max-w-sm gap-4">
    <EForm key={JSON.stringify(profile)} fields={fields} initialValues={profile} onSubmit={setProfile} submitText="更新预览"/>
    <p className="text-sm">{profile.name} · {profile.email}</p>
  </div>
}
