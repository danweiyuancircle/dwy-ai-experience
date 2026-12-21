/** @dwydev/eui 默认入口，直接提供 Blue 实现。 */

export * from './blue'
export { cn } from './utils/cn'
export type * from './types'
export {
  useFormField,
  FORM_ITEM_INJECTION_KEY,
  useConfigProvider,
  CONFIG_PROVIDER_KEY,
  useTheme,
  useMessage,
  useNotification,
  useMessageBox,
  useEuiMobile,
  DEFAULT_MOBILE_BREAKPOINT,
} from './composables'

// 这些通用基础组件仍由非 Blue 业务模块直接复用。
export { EStatistic } from './components/statistic'
export { EStepper } from './components/stepper'
export { ETypography } from './components/typography'

import type { App } from 'vue'
import * as blue from './blue'

const components = Object.fromEntries(
  Object.entries(blue).filter(([name, value]) => name.startsWith('E') && value),
)

export default {
  install(app: App) {
    for (const [name, component] of Object.entries(components)) {
      app.component(name, component)
    }
  },
}
