/** 服务端公开的新密码策略。 */
export interface PasswordPolicy {
  min_length: number
  min_classes: number
}

/** bcrypt 单次输入的字节上限。 */
export const PASSWORD_MAX_LENGTH = 72
/** 旧密码校验仍由登录接口决定。 */
export const CURRENT_PASSWORD_MAX_LENGTH = 128

const classes = [/[A-Z]/, /[a-z]/, /[0-9]/, /[^A-Za-z0-9]/]

/** 不裁剪、不归一化密码,按 Unicode 码点计算最小长度。 */
export function getPasswordValidationMessage(password: string, policy: PasswordPolicy): string | undefined {
  if ([...password].length < policy.min_length) return '密码至少 ' + policy.min_length + ' 位'
  if (new TextEncoder().encode(password).length > PASSWORD_MAX_LENGTH) return '密码不能超过 72 字节（UTF-8）'
  if (classes.filter(pattern => pattern.test(password)).length < policy.min_classes) {
    return '密码必须包含大写、小写、数字、特殊符号中至少 ' + policy.min_classes + ' 类'
  }
}
