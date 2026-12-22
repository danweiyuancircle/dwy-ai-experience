import { ERegisterPage } from '@dwydev/eui-react/auth'

export default function ERegisterPageDemo() {
  async function offline(): Promise<never> { throw new Error('演示未连接账户服务') }
  return <ERegisterPage policy={{min_length:8, min_classes:2}} onSendCode={offline} onSubmit={offline}/>
}
