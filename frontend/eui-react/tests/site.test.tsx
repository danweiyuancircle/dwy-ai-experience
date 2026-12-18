import { it, expect } from 'vitest'
import { renderToStaticMarkup } from 'react-dom/server'
import { EAccountLogin } from '../src/auth'
import { EPaymentStatus } from '../src/payment'
import { EChart } from '../src/charts'
import { EConfigProvider } from '../src/provider'
import { EButton, ETooltip } from '../src'

it('renders independent site sections without requiring browser globals', () => {
  const html = renderToStaticMarkup(<EConfigProvider>
    <ETooltip content="帮助"><EButton>说明</EButton></ETooltip>
    <EAccountLogin onSubmit={async () => { throw Error('渲染时禁止提交') }} />
    <EPaymentStatus status="pending" />
    <EChart label="访问量" data={[{ label: '今天', value: 0 }]} />
  </EConfigProvider>)
  expect(html).toContain('current-password')
  expect(html).toContain('说明')
  expect(html).toContain('支付')
  expect(html).toContain('访问量')
  expect(html).not.toMatch(/Infinity|NaN/)
})
