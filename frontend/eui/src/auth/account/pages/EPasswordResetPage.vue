<!--
  EPasswordResetPage 忘记密码/重置密码页(两步流程)
  Step1 验证邮箱:输入邮箱 + 邮箱验证码,通过后拿到短时效 reset_token
  Step2 设置新密码:输入两次新密码,凭 reset_token 提交,成功后 1.5 秒自动跳回登录页
-->
<script setup lang="ts">
import { EButton, ECard, EStepper, EForm, EFormItem, EInput } from '../../../index'
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { ArrowLeft } from 'lucide-vue-next'
import { useMessage } from '../../../index'
import { isApiBusinessError, isEmail, useCountdown, useFormPersist } from '../../../kit'
import EAuthCardHeader from '../components/EAuthCardHeader.vue'
import EAuthCodeField from '../components/EAuthCodeField.vue'
import EAuthShell from '../components/EAuthShell.vue'
import { ALTCHA_FAILED_MESSAGE, EMAIL_PATTERN } from '../model/constants'
import type { PasswordPolicy } from '../password'
import EPasswordFields from '../components/EPasswordFields.vue'
import { createPasswordRules } from '../components/rules'

// 路由工厂注入:主要用到 loginPath(重置成功回跳登录页)
// 注意:此处用内联 type 而非 import 的 AuthPageProps,
// 跨文件 interface 在 Vue SFC defineProps 中可能丢失字段(已遇 bug:loginPath 未传到运行时 props)
import type { AccountBrand, CodeOptions } from '../model/types'

const props = defineProps<AccountBrand & CodeOptions & {
  /** 来自当前应用认证能力接口。 */
  passwordPolicy: PasswordPolicy
  loginPath: string

  verifyForgotPassword: (email:string, code:string) => Promise<{data:{reset_token:string}}>
  resetPassword: (token:string, password:string) => Promise<unknown>
}>()

const router = useRouter()
const message = useMessage()
const { remaining: countdown, start: startCountdown } = useCountdown(0)
const currentStep = ref(1)
const steps = [{ title: '验证邮箱' }, { title: '设置新密码' }]

/**
 * 返回登录页:用 router.push 显式跳转,不依赖 router-link 的事件
 */
function handleBackToLogin() {
  router.push(props.loginPath)
}

// 刷新后回填邮箱（code 在内置敏感清单内，默认不持久）
const { form: verifyForm, reset: resetVerifyForm } = useFormPersist(props.namespace + ':auth:password-reset:verify', {
  email: '',
  code: '',
})
const verifyRules = {
  email: [
    { required: true, message: '请输入邮箱' },
    { pattern: EMAIL_PATTERN, message: '请输入有效的邮箱地址' },
  ],
  code: [{ required: true, message: '请输入验证码' }],
}
const isVerifying = ref(false)
const isSendingCode = ref(false)
const resetToken = ref('')
/** ALTCHA widget 一次性 payload；发码后必须 reset */
const altchaPayload = ref('')
/** 发码走 verify()；finally reset。未挂载时仍清空 payload */
const altchaRef = ref<{ verify: () => Promise<string | null>; reset: () => void } | null>(null)
/** 图片验证与发码请求共用 loading，文案按阶段切换 */
const sendCodeLoadingText = ref('正在验证…')

const passwordForm = ref({ password: '', confirmPassword: '' })
/** 新密码与确认字段统一交给 EUI 规则装配。 */
const passwordRules = createPasswordRules(() => props.passwordPolicy, () => passwordForm.value.password)
const isResetting = ref(false)

/**
 * Step1 发送邮箱验证码：邮箱快照 + 图片人工验证后再请求。
 * payload 一次性，finally 里 reset widget。
 */
async function handleSendCode() {
  if (!isEmail(verifyForm.value.email)) {
    message.error('请输入有效的邮箱地址')
    return
  }
  const email = verifyForm.value.email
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
    await props.sendEmailCode(email, altcha, 'reset')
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
 * Step1 下一步:校验邮箱+邮箱验证码,拿到 reset_token 后进入 Step2
 * @param values EForm 提交的字段集合(含 email / code)
 */
async function handleVerify(values: Record<string, unknown>) {
  isVerifying.value = true
  try {
    const response = await props.verifyForgotPassword(
      values.email as string,
      values.code as string,
    )
    resetToken.value = response.data.reset_token
    currentStep.value = 2
  } catch (err) {
    if (isApiBusinessError(err)) {
      message.error(err.message)
    } else {
      message.error('网络异常,请稍后重试')
    }
  } finally {
    isVerifying.value = false
  }
}

/**
 * Step2 重置密码:凭 reset_token 调后端改密,成功后 1.5 秒自动跳登录页
 * @param values EForm 提交的字段集合(含 password / confirmPassword)
 */
async function handleReset(values: Record<string, unknown>) {
  isResetting.value = true
  try {
    await props.resetPassword(resetToken.value, values.password as string)
    resetVerifyForm()
    message.success('密码重置成功')
    setTimeout(() => router.push(props.loginPath), 1500)
  } catch (err) {
    if (isApiBusinessError(err)) {
      message.error(err.message)
    } else {
      message.error('网络异常,请稍后重试')
    }
  } finally {
    isResetting.value = false
  }
}
</script>

<template>
  <EAuthShell :brand-name="brandName" :logo-src="logoSrc" :home-path="homePath">
    <template #above>
      <EButton
        type="button"
        variant="ghost"
        class="h-auto gap-1 bg-transparent p-0 text-sm font-normal text-muted-foreground hover:text-foreground"
        @click="handleBackToLogin"
      >
        <ArrowLeft class="size-4" />
        返回登录
      </EButton>
    </template>

    <ECard class="w-full min-w-0 border border-border py-4 shadow-sm sm:py-8">
      <EAuthCardHeader title="重置密码" description="验证注册邮箱后设置新密码" />
      <EStepper :model-value="currentStep" :items="steps" class="mb-8" />

      <EForm
        v-if="currentStep === 1"
        :model="verifyForm"
        :rules="verifyRules"
        label-position="top"
        @submit="handleVerify"
      >
        <EFormItem label="邮箱" prop="email" required>
          <EInput
            v-model="verifyForm.email"
            autocomplete="email"
            placeholder="请输入注册邮箱"
            :maxlength="254"
          />
        </EFormItem>
        <component :is="altchaWidget" ref="altchaRef" v-model="altchaPayload" />
        <EFormItem label="验证码" prop="code" required>
          <EAuthCodeField
            v-model="verifyForm.code"
            :countdown="countdown"
            :loading="isSendingCode"
            :loading-text="sendCodeLoadingText"
            @send="handleSendCode"
          />
        </EFormItem>
        <EButton type="submit" class="w-full" :loading="isVerifying">
          下一步
        </EButton>
      </EForm>

      <EForm
        v-if="currentStep === 2"
        :model="passwordForm"
        :rules="passwordRules"
        label-position="top"
        @submit="handleReset"
      >
        <EPasswordFields :policy="passwordPolicy"
          v-model:password="passwordForm.password"
          v-model:confirm-password="passwordForm.confirmPassword"
        />
        <EButton type="submit" class="w-full" :loading="isResetting">
          确认重置
        </EButton>
      </EForm>
    </ECard>
  </EAuthShell>
</template>
