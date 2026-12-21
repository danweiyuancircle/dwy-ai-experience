import { EButton, EConfigProvider, useTheme } from '@dwydev/eui-react'

export function EProviderPreview() {
  const { theme, setTheme } = useTheme()
  return <EButton onClick={() => setTheme(theme === 'dark' ? 'light' : 'dark')}>切换主题</EButton>
}

export default function EProviderDemo() {
  return <EConfigProvider defaultTheme="system"><EProviderPreview /></EConfigProvider>
}
