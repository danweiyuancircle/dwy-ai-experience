<script setup lang="ts">
import { computed, defineComponent, h, reactive, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { EButton, EDialog, EForm, EPanel, ETabs, useMessage } from '../src/core'
import {
  EAccountLogin, EAccountSettings, EAdminAiKeyCard, EApiKeyPage, EAuthCapabilities,
  EPasswordFields, EPasswordResetPage, ERegisterPage, createPasswordRules,
  type AdminKeyApi, type ApiKeyInfo, type KeyInfo, type SdkKeyApi, type SettingsApi,
} from '../src/auth/account-ui'

const message = useMessage()
const form = reactive({ password: '', confirmPassword: '' })
const policy = { min_length: 8, min_classes: 2 }
const rules = createPasswordRules(() => policy, () => form.password)
const capabilities = async () => ({ password_policy: policy, email_resend_after: 60 })
const tabs = [
  { key: 'login', label: '登录' }, { key: 'register', label: '注册' }, { key: 'reset', label: '找回密码' },
  { key: 'settings', label: '账户设置' }, { key: 'keys', label: '密钥' }, { key: 'policy', label: '密码校验' },
]
const router = useRouter()
const route = useRoute()
const tab = computed({
  get: () => route.path.slice(1) || 'login',
  set: (key: string) => { void router.replace('/' + key) },
})
const brand = {
  brandName: 'EUI', namespace: 'eui-playground', homePath: '/login',
  logoSrc: 'data:image/svg+xml,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="32"><rect width="64" height="32" rx="8" fill="#2563eb"/><text x="32" y="22" text-anchor="middle" font-family="sans-serif" font-weight="bold" font-size="18" fill="white">EUI</text></svg>'),
}

// 预览保留组件自身的表单校验，不创建会话或发送验证码。
async function unavailable(): Promise<never> {
  throw Object.assign(new Error('演示环境未连接认证服务'), { ecode: 'DEMO_ONLY', apiResponse: {} })
}
const challenge = defineComponent({
  inheritAttrs: false,
  setup(_, { expose }) {
    expose({ verify: unavailable, reset() {} })
    return () => null
  },
})
const security = { altchaWidget: challenge, cooldownSeconds: 60, passwordPolicy: policy }
const verification = { ...security, ...brand, loginPath: '/login', sendEmailCode: unavailable }
function agreement(title: string) {
  return { version: 'demo', dialog: defineComponent({
    setup: (_, { attrs }) => () => h(EDialog, { ...attrs, title, open: Boolean(attrs.open) },
      () => '仅供预览协议弹窗，勾选不会产生实际授权。'),
  }) }
}
const consent = { terms: agreement('用户协议'), privacy: agreement('隐私政策') }
const user = {
  uuid: 'demo', username: 'Demo', email: 'demo@example.com', has_password: true, created_at: new Date().toISOString(),
}
const profile = ref({ ...user })
async function refreshUser() { profile.value = { ...user } }
const settings: SettingsApi = {
  async fetchOwnEmail() { return { data: { email: user.email } } },
  async updateUsername(name) { user.username = name },
  sendEmailCode: unavailable, updateEmail: unavailable, changePassword: unavailable,
}
let sdk: ApiKeyInfo | null = null
async function issueSdk() {
  const uuid = String(++serial)
  const data = { uuid, access_key: 'demo-' + uuid, created_at: new Date().toISOString() }
  sdk = { ...data, sign_secret_masked: 'DEMO-****-' + uuid, last_used_at: null }
  return { data: { ...data, sign_secret: 'DEMO-ONLY-' + uuid } }
}
const sdkApi: SdkKeyApi = {
  async getApiKey() { return { data: sdk } },
  async getSdkConnection() { return { data: { base_url: 'https://example.invalid/' } } },
  createApiKey: issueSdk, resetApiKey: issueSdk,
}

let current: KeyInfo | null = null
let serial = 0
const api: AdminKeyApi = {
  async status() { return { data: current } },
  async revoke() { current = null },
  async issue() {
    const suffix = String(++serial).padStart(4, '0')
    current = { suffix, created_at: new Date().toISOString() }
    return { data: { ...current, key: 'DEMO-ONLY-' + suffix } }
  },
}
</script>

<template>
  <p class="text-sm text-muted-foreground">仅输入示例信息。邮箱草稿留在当前标签页，登录、注册、发信和改密服务未连接。</p>
  <ETabs v-model="tab" :items="tabs" class="min-w-0 gap-4 [&_[role=tablist]]:h-auto [&_[role=tablist]]:max-w-full [&_[role=tablist]]:flex-wrap [&_.min-h-svh]:min-h-0">
    <template #tab-login>
      <EAccountLogin v-bind="brand" register-path="/register" forgot-password-path="/reset"
        :password-login="unavailable" :on-authenticated="unavailable" />
    </template>
    <template #tab-register>
      <ERegisterPage v-bind="verification" :consent="consent" :email-register="unavailable" :on-authenticated="unavailable" />
    </template>
    <template #tab-reset>
      <EPasswordResetPage v-bind="verification" :verify-forgot-password="unavailable" :reset-password="unavailable" />
    </template>
    <template #tab-settings>
      <EAccountSettings v-bind="security" :api="settings" :current-user="() => profile" :refresh-user="refreshUser" />
    </template>
    <template #tab-keys>
      <EApiKeyPage :api="sdkApi"><template #admin><EAdminAiKeyCard :api="api" /></template></EApiKeyPage>
    </template>
    <template #tab-policy>
    <EPanel title="密码校验" description="EAuthCapabilities · EPasswordFields">
      <EAuthCapabilities v-slot="{ passwordPolicy }" :load-capabilities="capabilities">
        <EForm :model="form" :rules="rules" label-position="top" class="grid gap-4"
          @submit="message.success('密码符合规则，未保存')">
          <p class="text-sm text-muted-foreground">仅使用示例密码。至少 8 位，包含大小写字母、数字和符号中的两类。</p>
          <EPasswordFields v-model:password="form.password" v-model:confirm-password="form.confirmPassword" :policy="passwordPolicy" />
          <EButton type="submit" class="justify-self-start">验证密码</EButton>
        </EForm>
      </EAuthCapabilities>
    </EPanel>
    </template>
  </ETabs>
</template>
