import { EButton, useTheme } from '@dwydev/eui-react'

export default function EThemeDemo() {
  const { theme, setTheme, preset, setPreset } = useTheme()
  const colors = [
    ['neutral', '中性'], ['blue', '蓝色'], ['green', '绿色'], ['rose', '玫红'],
    ['orange', '橙色'], ['violet', '紫色'], ['slate', '石板灰'],
  ] as const
  const tokens = ['background', 'foreground', 'primary', 'secondary', 'accent', 'muted',
    'border', 'input', 'ring', 'destructive', 'success', 'warning', 'error', 'info', 'identity']
  return <div className="w-full">
    <div role="group" aria-label="明暗模式" className="mb-3 flex flex-wrap gap-2">
      {(['light', 'dark', 'system'] as const).map(mode =>
        <EButton key={mode} aria-pressed={theme === mode} variant={theme === mode ? 'default' : 'outline'}
          onClick={() => setTheme(mode)}>
          {{ light: '浅色', dark: '深色', system: '跟随系统' }[mode]}
        </EButton>)}
    </div>
    <div role="group" aria-label="品牌色" className="mb-6 flex flex-wrap gap-2">
      {colors.map(([color, label]) =>
        <EButton key={color} variant="outline" aria-pressed={preset === color}
          className="aria-pressed:border-primary aria-pressed:ring-1 aria-pressed:ring-primary"
          onClick={() => setPreset(color)}>
          <span aria-hidden className={`size-3 rounded-full ${color === 'neutral' ? 'bg-foreground' : 'bg-primary theme-' + color}`}/>
          {label}
        </EButton>)}
    </div>
    <div className="grid grid-cols-2 gap-4 sm:grid-cols-3 lg:grid-cols-5">
      {tokens.map(token => <div key={token}>
        <div className="h-14 rounded-lg border" style={{ backgroundColor: 'var(--' + token + ')' }}/>
        <code className="text-xs">--{token}</code>
      </div>)}
    </div>
  </div>
}
