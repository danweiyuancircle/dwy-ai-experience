import { describe, expect, it, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import { createMemoryHistory, createRouter } from 'vue-router'
import { EAccountLogin, ERegisterPage, EPasswordResetPage, EAccountSettings } from '../../src/auth/account'
import { EAuthCapabilities, EPasswordFields, createPasswordRules } from '../../src/auth/account'
import { EApiKeyPage } from '../../src/auth/api-key'
import { getPasswordValidationMessage } from '../../src/auth/account/password'

describe('用户端独立入口', () => {
  it('公开设密字段与规则，初设按动态策略校验且不要求旧密码', () => {
    expect(EPasswordFields).toBeDefined()
    const policy = { min_length: 12, min_classes: 3 }
    const rules = createPasswordRules(() => policy, () => 'A123456!')
    expect(rules.currentPassword).toBeUndefined()
    const rule = rules.password[1]
    expect(rule.validator!(rule, 'A123456!')).toBeInstanceOf(Error)
    policy.min_length = 8
    expect(rule.validator!(rule, 'A123456!')).toBe(true)
  })

  it('策略加载失败或邮箱未启用时不挂载表单，允许重新获取', async () => {
    const loadCapabilities = vi.fn()
      .mockRejectedValueOnce(new Error('private diagnostic'))
      .mockResolvedValueOnce({ password_policy: {min_length: 8, min_classes: 3}, email_resend_after: null })
      .mockResolvedValueOnce({ password_policy: {min_length: 12, min_classes: 2}, email_resend_after: 45 })
    const wrapper = mount(EAuthCapabilities, {
      props: { loadCapabilities },
      slots: { default: ({ passwordPolicy, cooldownSeconds }) =>
        [passwordPolicy.min_length, passwordPolicy.min_classes, cooldownSeconds].join('/') },
    })
    await flushPromises()
    expect(wrapper.text()).not.toContain('private diagnostic')
    for (let i = 0; i < 2; i++) {
      await wrapper.get('[data-testid="retry"]').trigger('click')
      await flushPromises()
    }
    expect(wrapper.text()).toBe('12/2/45')
    wrapper.unmount()
  })

  it('注册与重置遵守字节边界,设置页独立导出', () => {
    const policy = {min_length:8,min_classes:3}
    expect(getPasswordValidationMessage('aA1!',policy)).toBeTruthy()
    expect(getPasswordValidationMessage('A123456!',policy)).toBeUndefined()
    expect(getPasswordValidationMessage('A123456!',{min_length:15,min_classes:0})).toBeTruthy()
    expect(getPasswordValidationMessage('aA1!'.repeat(18),policy)).toBeUndefined()
    expect(getPasswordValidationMessage('aA1!' + '汉'.repeat(23),policy)).toBeTruthy()
    expect([ERegisterPage,EPasswordResetPage,EAccountSettings].every(Boolean)).toBe(true)
  })

  it('登录提交只走当前宿主,品牌来自参数', async () => {
    const router = createRouter({ history: createMemoryHistory(), routes: [{ path: '/', alias: '/forgot', component: EAccountLogin }] })
    await router.push('/')
    const login = vi.fn().mockRejectedValue(new Error('offline'))
    const wrapper = mount(EAccountLogin, {props: {
      brandName: 'Demo', logoSrc: '/test.svg', namespace:'test', registerPath:'/signup',
      forgotPasswordPath:'/forgot', passwordLogin: login, onAuthenticated:vi.fn(),
    }, global: {plugins:[router]}})
    expect(wrapper.text()).toContain('Demo')
    await wrapper.findComponent({name:'EForm'}).vm.$emit('submit',{email:'test@example.org',password:'abc'})
    await flushPromises()
    expect(login).toHaveBeenCalledOnce()
    wrapper.unmount()
  })

  it('普通账户只查询自己的密钥与服务地址', async () => {
    const api = {getApiKey:vi.fn().mockResolvedValue({data:null}),getSdkConnection:vi.fn().mockResolvedValue({data:{base_url:'https://example.org/'}}),createApiKey:vi.fn(),resetApiKey:vi.fn()}
    const wrapper = mount(EApiKeyPage,{ props:{api} })
    await flushPromises()
    expect(api.getApiKey).toHaveBeenCalledOnce()
    expect(wrapper.text()).not.toContain('AI Key')
    wrapper.unmount()
  })
})
