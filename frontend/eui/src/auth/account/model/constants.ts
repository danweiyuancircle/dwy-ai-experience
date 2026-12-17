

/**
 * 邮箱基础校验正则,与 ekit `isEmail` 近似,仅用于 EForm rules.pattern 的正则形态
 * 手动校验(`if (isEmail(x)) ...`)场景请直接用 `@dwydev/eui/kit` 的 `isEmail`
 */
export const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/
/** verify() 失败或空 payload 时的 toast，禁止写成「请先勾选」 */
export const ALTCHA_FAILED_MESSAGE = '人机验证失败，请重试'
