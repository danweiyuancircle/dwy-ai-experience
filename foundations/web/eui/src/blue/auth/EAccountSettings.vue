<script setup lang="ts">
import { useBlueLocale } from '../locale'
import { computed, reactive, ref, useId, watch, type Component } from 'vue'
import { ECard, ECardHeader, ECardContent, ECardTitle, ECardDescription, EButton, EInput, EForm, EFormItem, EFormDialog, useMessage } from '../index'
import type { SettingsApi, SettingsUser } from '../../auth/account/model/types'
import type { PasswordPolicy } from '../../auth/account/password'
import { EMAIL_PATTERN } from '../../auth/account/model/constants'
import { createPasswordRules } from '../../auth/account/components/rules'
import { formatDate, isApiBusinessError, useCountdown } from '../../kit'
import EPasswordFields from './EPasswordFields.vue'
import EEmailCode from './EEmailCode.vue'
import ESecretInput from './ESecretInput.vue'

const { t, locale } = useBlueLocale()

/** 仅展示当前用户的完整邮箱，切换身份时清空上一个账号的编辑状态。 */
const props = defineProps<{
  api:SettingsApi; currentUser:()=>SettingsUser|null; refreshUser:()=>Promise<void>
  altchaWidget:Component; cooldownSeconds:number; passwordPolicy:PasswordPolicy
}>()
const user = computed(() => props.currentUser())
const passwordSet = computed(() => Boolean(user.value?.has_password))
const labels = computed(() => ({
  username:t('修改用户名', 'Change username'), email:user.value?.email ? t('修改邮箱', 'Change email') : t('绑定邮箱', 'Link email'), password:passwordSet.value ? t('修改密码', 'Change password') : t('设置密码', 'Set password'),
}))
type Field = keyof typeof labels.value
const field = ref<Field>('username')
const open = ref(false)
const busy = ref(false)
const formId = useId()
const email = ref<string | null>()
const emailText = computed(() => email.value === null ? t('未绑定', 'Not linked') : email.value)
const failed = ref(false)
const reload = ref(0)
const message = useMessage()
const {remaining,start,stop} = useCountdown(0)
const blank = { username:'', email:'', code:'', currentPassword:'', password:'', confirmPassword:'' }
const form = reactive({...blank})
watch(()=>user.value?.uuid,()=>{
  open.value = false
  stop()
  Object.assign(form,blank)
})
watch([()=>user.value?.uuid,reload],async ([id],_,cleanup)=>{
  let valid = true
  cleanup(()=>{valid = false})
  failed.value = false
  email.value = undefined
  if (!id) return
  try {
    const {data} = await props.api.fetchOwnEmail()
    if (valid) email.value = data.email ?? null
  } catch {
    if (valid) failed.value = true
  }
},{immediate:true})
const rules = computed(() => {
  const passwords = createPasswordRules(()=>props.passwordPolicy,()=>form.password,{requireCurrentPassword:passwordSet.value, t})
  if (field.value === 'password') return passwords
  if (field.value === 'username') return {
    username:[{ required:true,pattern:/^[a-zA-Z0-9_-]{4,20}$/,message:t('用户名需为 4-20 位字母、数字、下划线或连字符', 'Use 4–20 letters, numbers, underscores or hyphens') }],
  }
  return {
    email:[{ required:true,pattern:EMAIL_PATTERN,message:t('请输入有效的邮箱地址', 'Enter a valid email address') },{max:254,message:t('邮箱不能超过 254 位', 'Email must be at most 254 characters')}],
    code:[{ required:true,min:4,max:8,message:t('邮箱验证码需为 4-8 位', 'Enter a 4–8 character email code') }],
    ...(passwordSet.value ? {currentPassword:[{required:true,message:t('已设置密码的账户需输入当前密码', 'Enter your current password')},passwords.currentPassword[1]]} : {}),
  }
})
function edit(key:Field) {
  Object.assign(form,blank,{username:user.value?.username ?? ''})
  field.value = key
  open.value = true
}
async function send(address:string,proof:string) {
  const id = user.value?.uuid
  await props.api.sendEmailCode(address,proof,'change_email')
  if (user.value?.uuid === id) start(props.cooldownSeconds)
}
async function save() {
  if (!user.value || busy.value || !open.value) return
  const id = user.value.uuid
  const current = passwordSet.value ? form.currentPassword : null
  busy.value = true
  try {
    if (field.value === 'username') await props.api.updateUsername(form.username)
    else if (field.value === 'email') await props.api.updateEmail(form.email,form.code,current)
    else await props.api.changePassword(current,form.password)
    if (id !== user.value?.uuid) return
    open.value = false
    if (field.value === 'email') reload.value++
    message.success(t(labels.value[field.value] + '成功', 'Account updated'))
    try { await props.refreshUser() }
    catch { message.error(t('账号已更新，请刷新页面查看', 'Account updated. Refresh to see the changes.')) }
  } catch (error) {
    message.error(isApiBusinessError(error) ? error.message : t('更新失败，请稍后重试', 'Update failed. Try again later.'))
  } finally { busy.value = false }
}
</script>
<template>
  <div class="mx-auto grid max-w-3xl gap-5">
    <ECard>
      <ECardHeader>
        <ECardTitle class="text-xl">{{ user?.username || t('个人设置', 'Personal settings') }}</ECardTitle>
        <ECardDescription v-if="emailText" class="break-all">{{ emailText }}</ECardDescription>
        <ECardDescription v-if="user?.created_at">{{ t('注册于 ' + formatDate(user.created_at), 'Registered on ' + new Date(user.created_at).toLocaleDateString(locale)) }}</ECardDescription>
      </ECardHeader>
    </ECard>
    <ECard>
      <ECardHeader><ECardTitle>{{ t('账号信息', 'Account information') }}</ECardTitle></ECardHeader>
      <ECardContent class="divide-y">
        <div class="pb-4 text-sm">{{ t('用户 ID', 'User ID') }}<p class="mt-1 break-all text-muted-foreground">{{ user?.uuid }}</p></div>
        <div class="flex items-center justify-between gap-3 py-4 text-sm">
          <div>{{ t('用户名', 'Username') }}<p class="mt-1 text-muted-foreground">{{ user?.username || t('未设置', 'Not set') }}</p></div>
          <EButton variant="outline" size="sm" :aria-label="t('修改用户名', 'Change username')" @click="edit('username')">{{ t('修改', 'Edit') }}</EButton>
        </div>
        <div class="flex flex-wrap items-center gap-3 pt-4 text-sm">
          <div class="mr-auto">{{ t('邮箱', 'Email') }}<p class="mt-1 break-all text-muted-foreground">{{ failed ? t('邮箱加载失败', 'Could not load email') : emailText ?? t('正在加载邮箱…', 'Loading email…') }}</p></div>
          <EButton v-if="failed" variant="ghost" size="sm" @click="reload++">{{ t('重试', 'Retry') }}</EButton>
          <EButton variant="outline" size="sm" :aria-label="labels.email" @click="edit('email')">{{ user?.email ? t('修改', 'Edit') : t('绑定', 'Link') }}</EButton>
        </div>
      </ECardContent>
    </ECard>
    <ECard>
      <ECardHeader><ECardTitle>{{ t('安全', 'Security') }}</ECardTitle></ECardHeader>
      <ECardContent class="flex items-center justify-between text-sm">
        <div>{{ t('密码', 'Password') }}<p class="mt-1 text-muted-foreground">{{ passwordSet ? t('已设置', 'Set') : t('未设置', 'Not set') }}</p></div>
        <EButton variant="outline" size="sm" :aria-label="labels.password" @click="edit('password')">{{ passwordSet ? t('修改', 'Edit') : t('设置', 'Set') }}</EButton>
      </ECardContent>
    </ECard>
    <EFormDialog v-model:open="open" :title="labels[field]" size="420px" :form="formId" :loading="busy">
      <EForm v-if="open" :id="formId" :model="form" :rules="rules" :disabled="busy" novalidate @submit="save">
        <EFormItem v-if="field === 'username'" :label="t('新用户名', 'New username')" prop="username" required>
          <EInput v-model="form.username" :aria-label="t('新用户名', 'New username')" maxlength="20" />
        </EFormItem>
        <template v-else-if="field === 'email'">
          <EFormItem :label="t('新邮箱', 'New email address')" prop="email" required>
            <EInput v-model="form.email" :aria-label="t('新邮箱', 'New email address')" type="email" maxlength="254" />
          </EFormItem>
          <EFormItem v-if="passwordSet" :label="t('当前密码', 'Current password')" prop="currentPassword" required>
            <ESecretInput v-model="form.currentPassword" :aria-label="t('当前密码', 'Current password')" autocomplete="current-password" maxlength="128" />
          </EFormItem>
          <EFormItem :label="t('邮箱验证码', 'Email verification code')" prop="code" required>
            <EEmailCode v-model="form.code" :widget="altchaWidget" :email="form.email" :cooldown="cooldownSeconds" :lock="remaining" :send="send" />
          </EFormItem>
        </template>
        <EPasswordFields v-else v-model:current-password="form.currentPassword" v-model:password="form.password"
          v-model:confirm-password="form.confirmPassword" :policy="passwordPolicy" :require-current-password="passwordSet" />
      </EForm>
    </EFormDialog>
  </div>
</template>
