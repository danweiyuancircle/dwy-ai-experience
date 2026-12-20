import { blueLocaleKey, useBlueLocale } from './locale'
import { createApp } from 'vue'
import { toast } from 'vue-sonner'
import EConfirmDialog from './EConfirmDialog.vue'
import type { EConfirmDialogProps } from '../components/confirm-dialog/types'

/** 在 EConfigProvider 下使用应用唯一的消息出口。 */
export function useMessage() { return toast }

/** 组件外使用默认中文，组件内继承最近的全局配置。 */
export function useMessageBox() {
  const { locale, t } = useBlueLocale()
  function ask(message: string, title = t('提示', 'Notice'), options: EConfirmDialogProps = {}, alertOnly = false) {
    return new Promise<'confirm' | 'cancel'>(resolve => {
      const app = createApp(EConfirmDialog, {
        ...options, alertOnly, message, title, open: true,
        onConfirm: () => finish('confirm'), onCancel: () => finish('cancel'),
      })
      function finish(result: 'confirm' | 'cancel') {
        app.unmount()
        resolve(result)
      }
      app.provide(blueLocaleKey, locale)
      app.mount(document.createElement('div'))
    })
  }
  return { confirm: ask, alert: (message: string, title?: string, options?: EConfirmDialogProps) => ask(message, title, options, true) }
}
