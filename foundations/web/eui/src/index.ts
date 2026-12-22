/** @dwydev/eui 默认入口。 */

export * from './core'
export { cn } from './utils/cn'
export type * from './types'
export {
  useFormField,
  FORM_ITEM_INJECTION_KEY,
  useConfigProvider,
  CONFIG_PROVIDER_KEY,
  useTheme,
  useNotification,
  useEuiMobile,
  DEFAULT_MOBILE_BREAKPOINT,
} from './composables'

// 这些通用基础组件仍由业务模块直接复用。
export { EStatistic } from './components/statistic'
export { EStepper } from './components/stepper'
export { ETypography } from './components/typography'

import type { App } from 'vue'
import * as core from './core'

const components = Object.fromEntries(
  Object.entries(core).filter(([name, value]) => name.startsWith('E') && value),
)

export default {
  install(app: App) {
    for (const [name, component] of Object.entries(components)) {
      app.component(name, component)
    }
  },
}
