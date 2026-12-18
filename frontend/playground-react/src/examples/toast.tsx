import { useToast, EButton } from '@dwydev/eui-react'

export default function EToastDemo() {
  const toast = useToast()
  return <EButton onClick={() => toast("预览提示", "info")}>显示消息</EButton>
}
