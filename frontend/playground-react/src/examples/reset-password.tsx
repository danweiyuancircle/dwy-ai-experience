import { EPasswordResetPage } from '@dwydev/eui-react/auth'

export default function EPasswordResetPageDemo() {
  async function offline(): Promise<never> { throw new Error('演示未连接账户服务') }
  return <EPasswordResetPage policy={{min_length:8, min_classes:2}} onSendCode={offline} onSubmit={offline}/>
}
