import { EAccountLogin } from '@dwydev/eui-react/auth'

export default function EAccountLoginDemo() {
  async function offline(): Promise<never> { throw new Error('演示未连接账户服务') }
  return <EAccountLogin onSubmit={offline}/>
}
