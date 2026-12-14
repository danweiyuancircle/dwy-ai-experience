import { describe, expect, it, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import { createMemoryHistory, createRouter } from 'vue-router'
import { EAccountLogin, ERegisterPage, EPasswordResetPage, EAccountSettings } from '../src/account'
import { EApiKeyPage } from '../src/api-key'
import { getPasswordValidationMessage } from '../src/account/password'

describe('用户端独立入口', () => {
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
