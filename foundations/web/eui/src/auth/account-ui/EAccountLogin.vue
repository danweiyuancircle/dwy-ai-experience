<script setup lang="ts">
import { useBlueLocale } from '../../core/locale'
import { ref } from 'vue'
import { useRoute } from 'vue-router'
import { EInput, EButton, ELabel, useMessage } from '../../core/index'
import { isApiBusinessError, useFormPersist, isEmail } from '../../kit'
import type { AccountBrand, AuthenticatedHook } from '../account/model/types'
import EAccountCard from './EAccountCard.vue'
import ESecretInput from './ESecretInput.vue'

const { t } = useBlueLocale()

/** 登录由宿主处理会话，namespace 隔离邮箱草稿。 */
const props = defineProps<AccountBrand & {
  onAuthenticated:AuthenticatedHook; registerPath:string; forgotPasswordPath:string
  passwordLogin:(credentials:{account:string;password:string})=>Promise<{data:{access_token:string}}>
}>()
const { form,reset } = useFormPersist(props.namespace + ':auth:email-login',{email:''})
const email = useRoute().query.email
if (typeof email === 'string') form.value.email = email
const password = ref('')
const busy = ref(false)
const message = useMessage()
async function login() {
  if (busy.value) return
  if (!isEmail(form.value.email) || !password.value) return message.error(t('请输入有效的邮箱和密码', 'Enter a valid email address and password'))
  busy.value = true
  try {
    const {data} = await props.passwordLogin({account:form.value.email,password:password.value})
    await props.onAuthenticated({accessToken:data.access_token})
    password.value = ''
    reset()
  } catch(error) {
    message.error(isApiBusinessError(error) ? error.message : t('登录失败，请稍后重试', 'Sign-in failed. Try again later.'))
  } finally { busy.value = false }
}
</script>
<template>
  <EAccountCard :brand="props" :title="t('登录', 'Sign in')" :description="t('使用注册邮箱登录' + brandName, 'Sign in to ' + brandName + ' with your registered email')">
    <form class="grid gap-4" @submit.prevent="login">
      <ELabel for="login-email">{{ t('邮箱', 'Email') }}</ELabel>
      <EInput id="login-email" v-model="form.email" name="email" type="email" required maxlength="254" autocomplete="email" :placeholder="t('请输入邮箱', 'Enter your email address')" />
      <ELabel for="login-password">{{ t('密码', 'Password') }}</ELabel>
      <ESecretInput id="login-password" v-model="password" name="password" required maxlength="128" autocomplete="current-password" :placeholder="t('请输入密码', 'Enter your password')" />
      <RouterLink class="text-sm text-primary" :to="forgotPasswordPath">{{ t('忘记密码？', 'Forgot your password?') }}</RouterLink>
      <EButton type="submit" :loading="busy">{{ t('登录', 'Sign in') }}</EButton>
      <RouterLink class="text-center text-sm text-primary" :to="registerPath">{{ t('还没有账号？立即注册', 'No account? Sign up') }}</RouterLink>
    </form>
  </EAccountCard>
</template>
