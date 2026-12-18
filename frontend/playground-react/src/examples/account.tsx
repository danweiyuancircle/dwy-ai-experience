import { EAccountSettings } from '@dwydev/eui-react/auth'

export default function EAccountSettingsDemo() {
  async function offline(): Promise<never> { throw new Error('演示未连接账户服务') }
  return <EAccountSettings username="Folio Press" email="studio@example.org" onRename={offline}/>
}
