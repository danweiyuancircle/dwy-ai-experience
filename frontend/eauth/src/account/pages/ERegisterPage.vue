<!--
  ERegisterPage 注册页(独立路由 /register)
  邮箱 + 邮箱验证码 + 密码 + 确认密码 + 用户协议勾选,注册成功自动登录跳转
  已注册邮箱发码静默 204(防枚举);注册提交时 EMAIL_EXISTS 自动回退到登录页并带入邮箱
  INVALID_EMAIL_CODE 提示验证码无效
  协议入口仅卡片内 Checkbox，不在页脚重复
-->
<script setup lang="ts">
import { ECard, EForm, EFormItem, EInput, ECheckbox, EButton } from '@dwydev/eui'
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { useMessage } from '@dwydev/eui'
import { isApiBusinessError, isEmail, useCountdown, useFormPersist } from '@dwydev/ekit'
import EAuthCardHeader from '../components/EAuthCardHeader.vue'
import EAuthCodeField from '../components/EAuthCodeField.vue'
import EAuthShell from '../components/EAuthShell.vue'
import { ALTCHA_FAILED_MESSAGE, EMAIL_PATTERN } from '../model/constants'
import type { PasswordPolicy } from '../password'
import EPasswordFields from '../components/EPasswordFields.vue'
import { createPasswordRules } from '../components/rules'

// 内联 type:跨文件 interface 在 Vue SFC defineProps 中可能丢失字段,统一在每页面内联声明
import type { AccountBrand, AuthenticatedHook, RegistrationConsent, CodeOptions } from '../model/types'

const props = defineProps<AccountBrand & CodeOptions & {
  /** 来自当前应用认证能力接口。 */
  passwordPolicy: PasswordPolicy
  loginPath: string
  onAuthenticated: AuthenticatedHook
  consent: RegistrationConsent
  emailRegister: (email:string, code:string, password:string, versions:{terms_version:string; privacy_version:string}) => Promise<{data:{access_token:string}}>
}>()

const router = useRouter()

const message = useMessage()
const { remaining: countdown, start: startCountdown } = useCountdown(0)

// 刷新后回填邮箱（password / confirmPassword / code 在内置敏感清单内，默认不持久）
const { form: registerForm, reset: resetRegisterForm } = useFormPersist(props.namespace + ':auth:register', {
  email: '',
  code: '',
  password: '',
  confirmPassword: '',
})
const registerRules = {
  email: [
    { required: true, message: '请输入邮箱' },
    { pattern: EMAIL_PATTERN, message: '请输入有效的邮箱地址' },
  ],
  code: [{ required: true, message: '请输入验证码' }],
  ...createPasswordRules(() => props.passwordPolicy, () => registerForm.value.password),
}
const isRegisterLoading = ref(false)
const isSendingCode = ref(false)
const isAgreed = ref(false)
/** ALTCHA 一次性 payload；发码后必须 reset */
const altchaPayload = ref('')
/** 发码走 verify()；finally reset。未挂载时仍清空 payload */
const altchaRef = ref<{ verify: () => Promise<string | null>; reset: () => void } | null>(null)
/** 图片验证与发码请求共用 loading，文案按阶段切换 */
const sendCodeLoadingText = ref('正在验证…')

/** 用户协议对话框开关 */
const isTermsDialogOpen = ref(false)
/** 隐私政策对话框开关 */
const isPrivacyDialogOpen = ref(false)

/**
 * 发送邮箱验证码：校验邮箱快照 → 图片人工验证 → POST send-code。
 * payload 一次性，finally 里 reset widget。
 */
async function handleSendCode() {
  if (!isEmail(registerForm.value.email)) {
    message.error('请输入有效的邮箱地址')
    return
  }
  const email = registerForm.value.email
  isSendingCode.value = true
  sendCodeLoadingText.value = '正在验证…'
  try {
    const altcha = await altchaRef.value?.verify()
    // 用户取消验证不当作网络或人机验证失败；finally 仍释放 loading。
    if (altcha === null) return
    if (!altcha) {
      message.error(ALTCHA_FAILED_MESSAGE)
      return
    }
    sendCodeLoadingText.value = '发送中…'
    // 已注册邮箱后端静默 204(防枚举),这里只会收到限流/预算类业务错误
    await props.sendEmailCode(email, altcha, 'register')
    message.success('验证码已发送到邮箱，请查收')
    startCountdown(props.cooldownSeconds)
  } catch (err) {
    if (isApiBusinessError(err)) {
      message.error(err.message)
    } else {
      message.error('网络异常,请稍后重试')
    }
  } finally {
    altchaRef.value?.reset()
    altchaPayload.value = ''
    isSendingCode.value = false
  }
}


/**
 * 把后端响应的 access_token 通过钩子写入调用方 auth store
 *
 * SDK 签名密钥 sign_secret 不在注册通道下发,用户在 API Key 页主动创建时获取。
 */
async function finishLogin(response: { access_token: string }) {
  await props.onAuthenticated({ accessToken: response.access_token })
}

/**
 * 跳转到登录页(用 router.push 避免 router-link 跨文件类型问题)
 */
function gotoLogin() {
  router.push(props.loginPath)
}

/**
 * 注册提交:必须勾选用户协议;EMAIL_EXISTS 自动跳登录,INVALID_EMAIL_CODE 提示验证码错
 * @param values EForm 提交的字段集合(含 email / code / password / confirmPassword)
 */
async function handleRegister(values: Record<string, unknown>) {
  if (!isAgreed.value) {
    message.error('请先同意《用户协议》和《隐私政策》')
    return
  }
  isRegisterLoading.value = true
  try {
    const response = await props.emailRegister(
      values.email as string,
      values.code as string,
      values.password as string,
      { terms_version: props.consent.terms.version, privacy_version: props.consent.privacy.version },
    )
    await finishLogin(response.data)
    resetRegisterForm()
    message.success('注册成功，已自动登录')
  } catch (err) {
    if (isApiBusinessError(err)) {
      message.error(err.message)
      // EMAIL_EXISTS 同时把用户带回登录页(预填邮箱),其余只 toast
      if (err.businessCode === 'EMAIL_EXISTS') {
        router.push({
          path: props.loginPath,
          query: { email: values.email as string },
        })
      }
    } else {
      message.error('网络异常,请稍后重试')
    }
  } finally {
    isRegisterLoading.value = false
  }
}
</script>

<template>
  <EAuthShell :brand-name="brandName" :logo-src="logoSrc" :home-path="homePath">
    <ECard class="w-full min-w-0 border border-border py-4 shadow-sm sm:py-8">
      <EAuthCardHeader title="创建账号" description="邮箱验证后即可注册" />

      <EForm :model="registerForm" :rules="registerRules" label-position="top" @submit="handleRegister">
        <EFormItem label="邮箱" prop="email" required>
          <EInput
            v-model="registerForm.email"
            name="email"
            autocomplete="email"
            placeholder="请输入邮箱"
            :maxlength="254"
          />
        </EFormItem>
        <component :is="altchaWidget" ref="altchaRef" v-model="altchaPayload" />
        <EFormItem label="验证码" prop="code" required>
          <EAuthCodeField
            v-model="registerForm.code"
            :countdown="countdown"
            :loading="isSendingCode"
            :loading-text="sendCodeLoadingText"
            @send="handleSendCode"
          />
        </EFormItem>
        <EPasswordFields :policy="passwordPolicy"
          v-model:password="registerForm.password"
          v-model:confirm-password="registerForm.confirmPassword"
          password-label="密码"
        />
        <div class="mb-4">
          <ECheckbox v-model="isAgreed">
            <span class="text-sm leading-relaxed">
              我已阅读并同意
              <EButton type="button" variant="link" class="h-auto p-0" @click.stop="isTermsDialogOpen = true">
                《用户协议》
              </EButton>
              和
              <EButton type="button" variant="link" class="h-auto p-0" @click.stop="isPrivacyDialogOpen = true">
                《隐私政策》
              </EButton>
            </span>
          </ECheckbox>
        </div>
        <EButton type="submit" class="w-full" :loading="isRegisterLoading">
          注册并登录
        </EButton>

        <div class="mt-6 text-center text-sm text-muted-foreground">
          已有账号?
          <EButton type="button" variant="link" class="ml-1 h-auto p-0" @click="gotoLogin">
            去登录
          </EButton>
        </div>
      </EForm>
    </ECard>

    <component :is="consent.terms.dialog" v-model:open="isTermsDialogOpen" />
    <component :is="consent.privacy.dialog" v-model:open="isPrivacyDialogOpen" />
  </EAuthShell>
</template>
