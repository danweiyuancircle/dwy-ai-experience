import type { InjectionKey, Ref } from 'vue'
import type { FormRule } from '../../types'
import type { EFormProps } from '../../components/form/types'

/** 一个表单共享一份字段错误，允许无表单的独立 EFormItem。 */
export const errorsKey: InjectionKey<Ref<Record<string, string>>> = Symbol()

async function check(rule: FormRule, value: unknown, fallback: string) {
  const message = rule.message || fallback
  if (value == null || value === '' || (Array.isArray(value) && !value.length)) {
    if (rule.required) return message
    if (!rule.validator) return
  }
  const size = typeof value === 'number' ? value : Array.isArray(value) ? value.length : String(value).length
  if ((rule.min != null && size < rule.min) || (rule.max != null && size > rule.max)
    || (rule.pattern && !rule.pattern.test(String(value)))
    || (rule.type === 'number' && !Number.isFinite(value))
    || (rule.type === 'email' && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(String(value)))) return message
  const validate = rule.validator
  if (!validate) return
  try {
    const result = await new Promise<ReturnType<typeof validate>>(resolve => {
      const output = validate(rule, value, resolve)
      if (output !== undefined || validate.length < 3) resolve(output)
    })
    if (result instanceof Error) return result.message || message
    if (typeof result === 'string') return result || message
    if (result === false) return message
  } catch (error) {
    if (error instanceof Error) return error.message || message
    throw error
  }
}

/** 在同一份模型快照上校验，保留各字段第一条错误。 */
export async function validateModel(rules: EFormProps['rules'], model: Record<string, unknown>, fallback: string) {
  const errors: Record<string, string> = {}
  if (!rules) return errors
  if ('safeParseAsync' in rules && typeof rules.safeParseAsync === 'function') {
    const result = await rules.safeParseAsync(model)
    if (!result.success) for (const issue of result.error.issues) errors[issue.path.join('.')] ??= issue.message
    return errors
  }
  for (const [key, entry] of Object.entries(rules)) {
    for (const rule of Array.isArray(entry) ? entry : [entry]) {
      const message = await check(rule, model[key], fallback)
      if (message) {
        errors[key] = message
        break
      }
    }
  }
  return errors
}
