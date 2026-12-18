import { EField, EInput } from '@dwydev/eui-react'

export default function EFieldDemo() {
  return <EField label="作品名" htmlFor="name" description="请输入作品的正式名称。">
    <EInput id="name"/>
  </EField>
}
