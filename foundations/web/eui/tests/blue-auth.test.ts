import { mount, flushPromises } from '@vue/test-utils'
import { it, expect, vi } from 'vitest'
import { EAuthCapabilities, EPasswordFields, EApiKeyPage, EAccountLogin, EAccountSettings } from '../src/auth/account-ui'
import { defineComponent, markRaw } from 'vue'
import { createMemoryHistory, createRouter } from 'vue-router'
import { ERegisterPage, createPasswordRules } from '../src/auth/account-ui'
import { EConfigProvider } from '../src/core'
import { EAdminAiKeyCard } from '../src/auth/api-key'
import { mockInsecureClipboard, restoreClipboard } from './helpers/mock-clipboard'

it('密码字段跟随语言切换，保留自定义标签和已输入内容', async () => {
  const page = mount(defineComponent({
    components: { EConfigProvider, EPasswordFields },
    props: { locale: String, label: String },
    data: () => ({ password: '', confirm: '' }),
    template: '<EConfigProvider :locale="locale"><EPasswordFields v-model:password="password" v-model:confirm-password="confirm" :policy="{ min_length: 8, min_classes: 3 }" :password-label="label" /></EConfigProvider>',
  }))
  try {
    expect(page.text()).toContain('新密码')
    const input = page.get('input[name=new-password]')
    await input.setValue('sample')
    await page.setProps({ locale: 'en-US' })
    expect(input.attributes('aria-label')).toBe('New password')
    expect(input.attributes('placeholder')).toContain('8 characters')
    expect(page.text()).toContain('Confirm password')
    expect(page.get('button').attributes('aria-label')).toBe('Show plain text')
    await page.setProps({ label: '专属口令' })
    expect(input.attributes('aria-label')).toBe('专属口令')
    await page.setProps({ locale: 'zh-CN' })
    expect(page.text()).toContain('确认密码')
    expect((input.element as HTMLInputElement).value).toBe('sample')
  } finally {
    page.unmount()
  }
})

it('密码规则默认中文，显式翻译只改变消息，不改变校验结果', () => {
  const policy = () => ({ min_length: 8, min_classes: 3 })
  const password = () => 'GoodPass1'
  const zh = createPasswordRules(policy, password)
  const en = createPasswordRules(policy, password, { t: (_, english) => english })
  expect(zh.password[0].message).toBe('请输入密码')
  expect(en.password[0].message).toBe('Enter your password')
  for (const rules of [zh, en]) {
    const rule = rules.password[1]
    expect(rule.validator!(rule, password(), vi.fn())).toBe(true)
    expect(rule.validator!(rule, 'abc', vi.fn())).toEqual(new Error(rules === zh ? '密码至少 8 位' : 'Use at least 8 characters'))
  }
})

it('注册协议的复选框展示同意文字并关联标签', () => {
  const widget = markRaw(defineComponent({ render: () => null }))
  const terms = { version: '1', dialog: widget }
  const page = mount(ERegisterPage, {
    props: {
      namespace: 'test', brandName: 'EUI', logoSrc: '/logo.svg', loginPath: '/login',
      consent: { terms, privacy: terms }, passwordPolicy: { min_length: 8, min_classes: 3 },
      cooldownSeconds: 60, altchaWidget: widget, sendEmailCode: vi.fn(), emailRegister: vi.fn(), onAuthenticated: vi.fn(),
    },
    global: { plugins: [createRouter({ history: createMemoryHistory(), routes: [{ path: '/', component: widget }] })] },
  })
  const id = page.get('[role=checkbox]').attributes('id')
  expect(page.get(`label[for="${id}"]`).text()).toBe('我已阅读并同意')
  page.unmount()
})

it('加载合法策略前不挂载表单，失败后可重试', async () => {
  const loadCapabilities = vi.fn().mockResolvedValueOnce({ password_policy: { min_length: 0, min_classes: 3 }, email_resend_after: 10 })
    .mockResolvedValue({ password_policy: { min_length: 8, min_classes: 3 }, email_resend_after: 10 })
  const page = mount(EAuthCapabilities, { props: { loadCapabilities }, slots: { default: '表单' } })
  await flushPromises()
  expect(page.text()).not.toContain('表单')
  await page.get('[data-testid=retry]').trigger('click')
  await flushPromises()
  expect(page.text()).toBe('表单')
  page.unmount()
})

it('初设密码默认隐藏且不要求旧密码', async () => {
  const page = mount(EPasswordFields, { props: { password: '', confirmPassword: '', policy: { min_length: 8, min_classes: 3 } } })
  expect(page.findAll('input[type=password]')).toHaveLength(2)
  await page.get('button').trigger('click')
  expect(page.get('input').attributes('type')).toBe('text')
  page.unmount()
})

it('普通账户只请求自身的凭证和连接信息', async () => {
  const api = { getApiKey: vi.fn().mockResolvedValue({data:null}), getSdkConnection: vi.fn().mockResolvedValue({data:{base_url:'https://example.org/'}}), createApiKey: vi.fn(), resetApiKey: vi.fn() }
  const page = mount(EApiKeyPage, {props:{api}})
  await flushPromises()
  expect(page.text()).toContain('https://example.org/')
  expect(page.text()).not.toContain('AI Key')
  expect(api.createApiKey).not.toHaveBeenCalled()
  page.unmount()
})

it('没有 Clipboard API 时仍可复制新生成的 AI Key', async () => {
  const setData = mockInsecureClipboard(true)
  const api = { status: vi.fn().mockResolvedValue({data:null}), revoke: vi.fn(), issue: vi.fn().mockResolvedValue({data:{suffix:'0001',created_at:'2026-01-01T00:00:00Z',key:'demo-key-0001'}}) }
  const card = mount(EAdminAiKeyCard, {props:{api}})
  await flushPromises()
  await card.get('button').trigger('click')
  await flushPromises()
  await card.findAll('button').find(button => button.text() === '复制')!.trigger('click')
  await flushPromises()
  restoreClipboard()
  expect(setData).toHaveBeenCalledWith('text/plain', 'demo-key-0001')
  card.unmount()
})

it('改邮箱验证后关闭再打开保持冷却时间，不重复发送', async () => {
  const api = {
    fetchOwnEmail:vi.fn().mockResolvedValue({data:{email:'abc@example.org'}}),
    updateUsername:vi.fn(),updateEmail:vi.fn(),sendEmailCode:vi.fn(),changePassword:vi.fn(),
  }
  const page = mount(EAccountSettings,{props:{
    api, refreshUser:vi.fn(),cooldownSeconds:45,passwordPolicy:{min_length:8,min_classes:3},
    currentUser:()=>({uuid:'uid',username:'tester',email:'a***@example.org',created_at:'',has_password:true}),
    altchaWidget:markRaw(defineComponent({setup(_, { expose }) {
      expose({verify:async ()=>'sample',reset:vi.fn()})
      return ()=>null
    }})),
  },global:{stubs:{EDialog:{template:'<div><slot /><slot name="footer" /></div>'}}}})
  await flushPromises()
  expect(page.text()).toContain('abc@example.org')
  expect(page.text()).not.toContain('a***@example.org')
  expect(page.get('.max-w-3xl').classes()).toContain('w-full')
  await page.get('[aria-label="修改邮箱"]').trigger('click')
  await page.get('input[type=email]').setValue('new@example.org')
  await page.getComponent({name:'EEmailCode'}).get('button').trigger('click')
  await flushPromises()
  expect(api.sendEmailCode).toHaveBeenCalledWith('new@example.org','sample','change_email')
  page.getComponent({name:'EFormDialog'}).vm.$emit('update:open',false)
  await flushPromises()
  await page.get('[aria-label="修改邮箱"]').trigger('click')
  expect(page.getComponent({name:'EEmailCode'}).get('button').attributes('disabled')).toBeDefined()
  page.unmount()
})

it('登录凭证和会话只交给宿主', async () => {
  const router = createRouter({history:createMemoryHistory(), routes:[{path:'/', component:EAccountLogin}]})
  await router.push('/')
  const passwordLogin = vi.fn().mockResolvedValue({data:{access_token:'sample'}})
  const onAuthenticated = vi.fn()
  const page = mount(EAccountLogin,{props:{brandName:'Demo',logoSrc:'/logo.svg',namespace:'demo',forgotPasswordPath:'/',registerPath:'/',passwordLogin,onAuthenticated},global:{plugins:[router]}})
  await page.get('input[type=email]').setValue('user@example.org')
  await page.get('input[type=password]').setValue('password')
  await page.get('form').trigger('submit')
  await flushPromises()
  expect(passwordLogin).toHaveBeenCalledWith({account:'user@example.org',password:'password'})
  expect(onAuthenticated).toHaveBeenCalledWith({accessToken:'sample'})
  page.unmount()
})
