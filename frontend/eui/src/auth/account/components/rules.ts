/** 业务密码规则仅装配 EUI FormRule；校验引擎仍由 EForm 提供。 */
import type { FormRule } from '../../../index'
import { type PasswordPolicy, CURRENT_PASSWORD_MAX_LENGTH, PASSWORD_MAX_LENGTH, getPasswordValidationMessage } from '../password'

/** 字段命名适配已有表单，不负责 API、会话或路由流程。 */
export interface PasswordRulesOptions {
  /** 由组件传入当前语言的文案选择函数，省略时沿用中文。 */
  t?: (zh: string, en: string) => string
  /** 设置页已有 newPassword 字段，其余入口使用 password。 */
  passwordProp?: string
  /** 仅修改已有密码时要求旧密码；初设不注册该字段。 */
  requireCurrentPassword?: boolean
}

/** 用 getter 读取最新密码，确认密码不会捕获创建规则时的旧值。 */
export function createPasswordRules(
  policy: () => PasswordPolicy,
  getPassword: () => string,
  { passwordProp = 'password', requireCurrentPassword = false, t = zh => zh }: PasswordRulesOptions = {},
): Record<string, FormRule[]> {
  const rules: Record<string, FormRule[]> = {
    [passwordProp]: [
      { required: true, message: t('请输入密码', 'Enter your password') },
      {
        validator: (_rule, value) => {
          const message = getPasswordValidationMessage(value as string, policy(), t)
          return message === undefined || new Error(message)
        },
      },
    ],
    confirmPassword: [
      { required: true, message: t('请再次输入密码', 'Re-enter your password') },
      { max: PASSWORD_MAX_LENGTH, message: t(`确认密码不能超过 ${PASSWORD_MAX_LENGTH} 位`, `Confirm password must be at most ${PASSWORD_MAX_LENGTH} characters`) },
      { validator: (_rule, value) => value === getPassword() || new Error(t('两次输入的密码不一致', 'Passwords do not match')) },
    ],
  }
  if (requireCurrentPassword) {
    rules.currentPassword = [
      { required: true, message: t('请输入当前密码', 'Enter your current password') },
      { max: CURRENT_PASSWORD_MAX_LENGTH, message: t(`当前密码不能超过 ${CURRENT_PASSWORD_MAX_LENGTH} 位`, `Current password must be at most ${CURRENT_PASSWORD_MAX_LENGTH} characters`) },
    ]
  }
  return rules
}
