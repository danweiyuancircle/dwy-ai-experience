import type { Component } from 'vue'

/** 提交成功后由宿主保存登录态并完成跳转。 */
export type AuthenticatedHook = (session: {accessToken: string}) => Promise<void> | void

/** 登录和注册页面由宿主提供品牌与持久化隔离域。 */
export interface AccountBrand {
  brandName: string
  logoSrc: string
  namespace: string
  homePath?: string
}

/** 直接使用服务端公布的验证码冷却时间和验证控件。 */
export interface CodeOptions {
  cooldownSeconds: number
  altchaWidget: Component
  sendEmailCode: (email:string, proof:string, purpose:'register'|'reset') => Promise<unknown>
}

/** 注册协议版本与对应的正文展示组件必须来自同一份宿主配置。 */
export interface RegistrationConsent {
  terms: { version:string; dialog:Component }
  privacy: { version:string; dialog:Component }
}

/** 个人中心只依赖可展示的资料。 */
export interface SettingsUser {
  uuid:string
  username:string|null
  email:string|null
  has_password:boolean
  created_at:string
}

/** 仅使用当前登录会话操作个人资料。 */
export interface SettingsApi {
  fetchOwnEmail(): Promise<{data:{email:string|null}}>
  updateUsername(name:string): Promise<unknown>
  sendEmailCode(email:string, proof:string, purpose:'change_email'): Promise<unknown>
  updateEmail(email:string, code:string, current:string|null): Promise<unknown>
  changePassword(current:string|null, password:string): Promise<unknown>
}
