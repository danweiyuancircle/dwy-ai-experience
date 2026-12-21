import { EApiKeyPage } from '@dwydev/eui-react/auth'

export default function EApiKeyPageDemo() {
  async function offline(): Promise<never> { throw new Error('演示未连接账户服务') }
  return <EApiKeyPage accountId="preview" info={null} onIssue={offline}/>
}
