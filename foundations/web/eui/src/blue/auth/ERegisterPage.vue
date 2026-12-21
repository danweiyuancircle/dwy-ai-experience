<script setup lang="ts">
import { useBlueLocale } from '../locale'
import { computed, reactive, ref } from 'vue'
import { useRouter } from 'vue-router'
import { EInput, ECheckbox, EButton, EForm, EFormItem, useMessage } from '../index'
import { isApiBusinessError, useFormPersist } from '../../kit'
import type { AccountBrand, AuthenticatedHook, CodeOptions, RegistrationConsent } from '../../auth/account/model/types'
import type { PasswordPolicy } from '../../auth/account/password'
import { EMAIL_PATTERN } from '../../auth/account/model/constants'
import { createPasswordRules } from '../../auth/account/components/rules'
import EAccountCard from './EAccountCard.vue'
import EEmailCode from './EEmailCode.vue'
import EPasswordFields from './EPasswordFields.vue'

const { t } = useBlueLocale()

/** 注册要求宿主提供协议版本和验证码组件，成功后仅传递会话给宿主。 */
const props = defineProps<AccountBrand & CodeOptions & {
  passwordPolicy:PasswordPolicy; loginPath:string; consent:RegistrationConsent; onAuthenticated:AuthenticatedHook
  emailRegister:(email:string, code:string, password:string, versions:{terms_version:string; privacy_version:string})=>Promise<{data:{access_token:string}}>
}>()
const {form:draft,reset} = useFormPersist(props.namespace + ':auth:register',{email:''})
const form = reactive({ email:draft.value.email, code:'',password:'',confirmPassword:'' })
const rules = computed(() => ({
  email:[{required:true,pattern:EMAIL_PATTERN,message:t('请输入有效的邮箱地址', 'Enter a valid email address')}],
  code:[{required:true,message:t('请输入验证码', 'Enter the verification code')}],
  ...createPasswordRules(()=>props.passwordPolicy,()=>form.password,{ t }),
}))
const agreed = ref(false)
const terms = ref(false)
const privacy = ref(false)
const busy = ref(false)
const message = useMessage()
const router = useRouter()
async function register(values:Record<string,string>) {
  if (busy.value) return
  if (!agreed.value) return message.error(t('请先同意《用户协议》和《隐私政策》', 'Accept the Terms of Service and Privacy Policy first'))
  busy.value = true
  const {email,code,password} = values
  try {
    const {data} = await props.emailRegister(email,code,password,{
      terms_version:props.consent.terms.version,privacy_version:props.consent.privacy.version,
    })
    await props.onAuthenticated({accessToken:data.access_token})
    reset()
    message.success(t('注册成功，已自动登录', 'Account created. You are now signed in.'))
  } catch(error) {
    message.error(isApiBusinessError(error) ? error.message : t('注册失败，请稍后重试', 'Sign-up failed. Try again later.'))
    if (isApiBusinessError(error) && error.ecode === 'EMAIL_EXISTS') {
      await router.push({path:props.loginPath,query:{email}})
    }
  } finally { busy.value = false }
}
</script>
<template>
  <EAccountCard :brand="props" :title="t('注册', 'Sign up')" :description="t('创建 ' + brandName + ' 账号', 'Create a ' + brandName + ' account')">
    <EForm :model="form" :rules="rules" label-position="top" class="grid gap-4" @submit="register">
      <EFormItem :label="t('邮箱', 'Email')" prop="email" required>
        <EInput v-model="form.email" :aria-label="t('邮箱', 'Email')" maxlength="254" type="email" autocomplete="email" :placeholder="t('请输入邮箱', 'Enter your email address')" @blur="draft.email = form.email" />
      </EFormItem>
      <EFormItem :label="t('邮箱验证码', 'Email verification code')" prop="code" required>
        <EEmailCode v-model="form.code" :widget="altchaWidget" :email="form.email" :cooldown="cooldownSeconds" :send="(email, proof) => sendEmailCode(email, proof, 'register')" />
      </EFormItem>
      <EPasswordFields v-model:password="form.password" v-model:confirm-password="form.confirmPassword" :policy="passwordPolicy" :password-label="t('密码', 'Password')" />
      <div class="flex flex-wrap items-center gap-x-1 text-sm">
        <ECheckbox v-model="agreed" :label="t('我已阅读并同意', 'I have read and agree to the')" />
        <EButton type="button" variant="link" class="px-0" @click="terms = true">{{ t('《用户协议》', 'Terms of Service') }}</EButton>{{ t('和', 'and') }}
        <EButton type="button" variant="link" class="px-0" @click="privacy = true">{{ t('《隐私政策》', 'Privacy Policy') }}</EButton>
      </div>
      <EButton type="submit" :loading="busy">{{ t('注册', 'Sign up') }}</EButton>
      <RouterLink class="text-center text-sm text-primary" :to="loginPath">{{ t('已有账号？立即登录', 'Already have an account? Sign in') }}</RouterLink>
    </EForm>
    <component :is="consent.terms.dialog" v-model:open="terms" />
    <component :is="consent.privacy.dialog" v-model:open="privacy" />
  </EAccountCard>
</template>
