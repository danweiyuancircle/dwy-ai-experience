<script setup lang="ts">
import { useBlueLocale } from '../locale'
import { computed, reactive, ref } from 'vue'
import { useRouter } from 'vue-router'
import { EInput, EButton, EForm, ELabel, useMessage } from '../index'
import { isApiBusinessError, useFormPersist, isEmail } from '../../kit'
import type { AccountBrand, CodeOptions } from '../../auth/account/model/types'
import type { PasswordPolicy } from '../../auth/account/password'
import { createPasswordRules } from '../../auth/account/components/rules'
import EAccountCard from './EAccountCard.vue'
import EEmailCode from './EEmailCode.vue'
import EPasswordFields from './EPasswordFields.vue'

const { t } = useBlueLocale()

/** 验证成功后仅在当前组件内保存一次性重置令牌。 */
const props = defineProps<AccountBrand & CodeOptions & {
  passwordPolicy:PasswordPolicy; loginPath:string
  verifyForgotPassword:(email:string, code:string)=>Promise<{data:{reset_token:string}}>
  resetPassword:(token:string,password:string)=>Promise<unknown>
}>()
const {form,reset} = useFormPersist(props.namespace + ':auth:password-reset:verify',{email:''})
const code = ref('')
const token = ref('')
const fields = reactive({password:'',confirmPassword:''})
const rules = computed(() => createPasswordRules(()=>props.passwordPolicy,()=>fields.password,{ t }))
const busy = ref(false)
const message = useMessage()
const router = useRouter()
async function submit() {
  if (busy.value) return
  busy.value = true
  try {
    if (!token.value) {
      if (!isEmail(form.value.email) || !code.value) return message.error(t('请输入邮箱和验证码', 'Enter your email and verification code'))
      const {data} = await props.verifyForgotPassword(form.value.email,code.value)
      if (!data.reset_token) return message.error(t('未获取到重置凭证，请重试', 'Could not obtain a reset token. Try again.'))
      token.value = data.reset_token
      code.value = ''
      reset()
      return
    }
    await props.resetPassword(token.value,fields.password)
    token.value = ''
    message.success(t('密码重置成功', 'Password reset'))
    await router.push(props.loginPath)
  } catch (error) {
    message.error(isApiBusinessError(error) ? error.message : t('操作失败，请稍后重试', 'Action failed. Try again later.'))
  } finally { busy.value = false }
}
</script>
<template>
  <EAccountCard :brand="props" :title="t('重置密码', 'Reset password')" :description="token ? t('设置新密码', 'Set a new password') : t('验证注册邮箱', 'Verify your registered email address')">
    <form v-if="!token" class="grid gap-4" @submit.prevent="submit">
      <ELabel for="reset-email">{{ t('邮箱', 'Email') }}</ELabel>
      <EInput id="reset-email" v-model="form.email" name="email" type="email" required maxlength="254" autocomplete="email" :placeholder="t('请输入邮箱', 'Enter your email address')" />
      <ELabel>{{ t('邮箱验证码', 'Email verification code') }}</ELabel>
      <EEmailCode v-model="code" :widget="altchaWidget" :email="form.email" :cooldown="cooldownSeconds" :send="(email, proof) => sendEmailCode(email, proof, 'reset')" />
      <EButton type="submit" :loading="busy">{{ t('下一步', 'Next') }}</EButton>
    </form>
    <EForm v-else :model="fields" :rules="rules" label-position="top" class="grid gap-4" @submit="submit">
      <EPasswordFields v-model:password="fields.password" v-model:confirm-password="fields.confirmPassword" :policy="passwordPolicy" />
      <EButton type="submit" :loading="busy">{{ t('重置密码', 'Reset password') }}</EButton>
    </EForm>
    <RouterLink class="mt-4 block text-center text-sm text-primary" :to="loginPath">{{ t('返回登录', 'Back to sign in') }}</RouterLink>
  </EAccountCard>
</template>
