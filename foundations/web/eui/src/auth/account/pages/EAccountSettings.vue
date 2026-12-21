<!--
  个人设置页面
  以列表形式展示用户名、邮箱、密码、注册时间,每项通过独立对话框编辑
  修改邮箱需向新邮箱发验证码完成确认(冷却),密码修改支持首次设置(无当前密码)场景
  登录态经 Props 注入(currentUser getter / refreshUser / altchaWidget),
  本 feature 不反向依赖宿主 store,可被任何同后端约定的项目复用
-->
<script setup lang="ts">
import { ECard, ESeparator, EButton, EInput } from '../../../index'
import { computed, nextTick, ref, useId, watch } from 'vue'
import { EForm, EFormItem, EFormDialog, useMessage, type EFormExpose } from '../../../index'
import { EAccountSummary, ESettingsRow } from '../../../admin/components'
import type { PasswordPolicy } from '../password'
import EPasswordFields from '../components/EPasswordFields.vue'
import { createPasswordRules } from '../components/rules'
import { formatDate, isApiBusinessError, isEmail, useCountdown } from '../../../kit'
import { CURRENT_PASSWORD_MAX_LENGTH } from '../password'
import type { Component } from 'vue'
import type { SettingsUser, SettingsApi } from '../model/types'

const props = defineProps<{
  /** 来自当前应用认证能力接口。 */
  passwordPolicy: PasswordPolicy
  /** 当前会话的个人信息与操作。 */
  api: SettingsApi
  currentUser: () => SettingsUser | null
  refreshUser: () => Promise<void>
  altchaWidget: Component
  cooldownSeconds: number
}>()

const message = useMessage()
/** 当前用户资料:props getter 转响应式计算值,模板与 computed 统一走这里 */
const user = computed(() => props.currentUser())
const ownEmail = ref<string | null>()
const emailLoadFailed = ref(false)
const emailLoadAttempt = ref(0)
const emailDisplay = computed(() => {
  if (emailLoadFailed.value) return '邮箱加载失败'
  if (ownEmail.value === undefined) return '正在加载邮箱…'
  return ownEmail.value ?? '未绑定邮箱'
})

watch([() => user.value?.uuid, emailLoadAttempt], async ([uuid], _, onCleanup) => {
  ownEmail.value = undefined
  emailLoadFailed.value = false
  if (!uuid) return

  // 切换账号或离开页面时，禁止旧会话的响应回填完整邮箱。
  let current = true
  onCleanup(() => { current = false })
  try {
    const { data } = await props.api.fetchOwnEmail()
    if (current) ownEmail.value = data.email
  } catch {
    if (current) emailLoadFailed.value = true
  }
}, { immediate: true, flush: 'sync' })

/** 用户名编辑对话框开关 */
const isUsernameDialogOpen = ref(false)
/** 邮箱编辑对话框开关 */
const isEmailDialogOpen = ref(false)
/** 密码编辑对话框开关 */
const isPasswordDialogOpen = ref(false)
/** 同一页面的三个外部提交按钮各关联唯一 form，useId 保证 SSR 水合稳定。 */
const usernameFormId = useId()
const emailFormId = useId()
const passwordFormId = useId()
/** 用户名 4-20；与后端/展示栏 maxlength 同一上限，禁止再用 32 */
const USERNAME_MAX_LENGTH = 20
/** 用户名字符集与长度，前后端同一条 */
const USERNAME_PATTERN = /^[a-zA-Z0-9_-]{4,20}$/
/** 用户名格式错误文案，由 EForm 字段级展示。 */
const USERNAME_PATTERN_MESSAGE = '用户名需为 4-20 位字母、数字、下划线或连字符'

/** 用户名表单 */
const usernameForm = ref({ username: '' })
/** 打开弹窗后清掉上一轮红字，避免预填用户名触发校验 */
const usernameFormRef = ref<EFormExpose | null>(null)
/** 提交用户名 loading */
const isUpdatingUsername = ref(false)
/** 邮箱表单:新邮箱 + 当前密码(已设密用户再认证必填)+ 邮箱验证码(发送到新邮箱) */
const emailForm = ref({ newEmail: '', currentPassword: '', emailCode: '' })
/** 重开邮箱弹窗时清除上一轮校验状态。 */
const emailFormRef = ref<EFormExpose | null>(null)
/** 提交邮箱 loading */
const isUpdatingEmail = ref(false)
/** 发送邮箱验证码 loading */
const isSendingEmailCode = ref(false)
/** 邮箱验证码重发冷却秒数(倒计时) */
const { remaining: emailCodeCooldown, start: startEmailCooldown, stop: stopEmailCooldown } = useCountdown(0)
watch(() => user.value?.uuid, () => stopEmailCooldown())
/** ALTCHA 一次性 payload；发码后必须 reset */
const altchaPayload = ref('')
/** 对话框关闭时 widget 可能不在 DOM，reset 可空 */
const altchaRef = ref<{ verify: () => Promise<string | null>; reset: () => void } | null>(null)
/** 图片验证与发码请求共用 loading，文案按阶段切换 */
const sendCodeLoadingText = ref('正在验证…')
/** 密码表单:当前密码(可选)+ 新密码 + 确认 */
const passwordForm = ref({ currentPassword: '', newPassword: '', confirmPassword: '' })
/** 打开改密弹窗后清校验，空栏不能一打开就红 */
const passwordFormRef = ref<EFormExpose | null>(null)
/** 提交密码 loading */
const isUpdatingPassword = ref(false)
/** 当前账户是否已设置过密码(决定对话框是"修改密码"还是"设置密码") */
const hasPassword = computed(() => user.value?.has_password ?? false)

/** 改用户名：边输边校，确定走 EForm submit */
const usernameRules = {
  username: [
    { required: true, message: '请输入用户名' },
    { pattern: USERNAME_PATTERN, message: USERNAME_PATTERN_MESSAGE },
  ],
}

/** 邮箱、验证码来自用户输入；旧密码只复用登录长度，不校复杂度。 */
const emailRules = computed(() => ({
  newEmail: [
    { required: true, message: '请输入新邮箱' },
    { max: 254, message: '邮箱不能超过 254 位' },
    { validator: (_rule: unknown, value: unknown) => isEmail(value as string) || new Error('请输入有效的邮箱地址') },
  ],
  emailCode: [
    { required: true, message: '请输入邮箱验证码' },
    { min: 4, max: 8, message: '邮箱验证码需为 4-8 位' },
  ],
  currentPassword: hasPassword.value ? [
    { required: true, message: '已设置密码的账户需输入当前密码' },
    { max: CURRENT_PASSWORD_MAX_LENGTH, message: `当前密码不能超过 ${CURRENT_PASSWORD_MAX_LENGTH} 位` },
  ] : [],
}))

/** 已设密账号才要求旧密码；新密码与确认规则由字段组统一装配。 */
const passwordRules = computed(() => createPasswordRules(() => props.passwordPolicy, () => passwordForm.value.newPassword, {
  passwordProp: 'newPassword', requireCurrentPassword: hasPassword.value,
}))

/**
 * 打开用户名编辑对话框,并用当前用户名预填表单。
 * 预填后清校验，避免打开瞬间出红字。
 */
function openUsernameDialog() {
  usernameForm.value.username = user.value?.username ?? ''
  isUsernameDialogOpen.value = true
  void nextTick(() => usernameFormRef.value?.clearValidate())
}

/**
 * 提交用户名修改:前端先做格式校验,再调后端并刷新用户信息
 */
async function handleUpdateUsername() {
  if (isUpdatingUsername.value) return
  isUpdatingUsername.value = true
  try {
    await props.api.updateUsername(usernameForm.value.username)
    await props.refreshUser()
    isUsernameDialogOpen.value = false
    message.success('用户名已修改')
  } catch (err) {
    if (isApiBusinessError(err)) {
      message.error(err.message)
    } else {
      message.error('网络异常,请稍后重试')
    }
  } finally {
    isUpdatingUsername.value = false
  }
}

/**
 * 打开邮箱修改对话框。重置表单，保留当前账号的冷却，并作废上一轮 ALTCHA payload。
 */
function openEmailDialog() {
  emailForm.value = { newEmail: '', currentPassword: '', emailCode: '' }
  altchaRef.value?.reset()
  altchaPayload.value = ''
  isEmailDialogOpen.value = true
  void nextTick(() => emailFormRef.value?.clearValidate())
}

/**
 * 发送邮箱验证码到新邮箱。点按钮时弹出图片挑战；payload 一次性，finally 清空。
 */
async function handleSendEmailCode() {
  if (isSendingEmailCode.value || emailCodeCooldown.value > 0) return
  if (emailForm.value.newEmail.length > 254 || !isEmail(emailForm.value.newEmail)) {
    message.error('请输入有效的邮箱地址')
    return
  }
  const email = emailForm.value.newEmail
  isSendingEmailCode.value = true
  sendCodeLoadingText.value = '正在验证…'
  try {
    const altcha = await altchaRef.value?.verify()
    // 取消图片挑战静默结束；错误和过期仍提示重试。
    if (altcha === null) return
    if (!altcha) {
      message.error('人机验证失败，请重试')
      return
    }
    sendCodeLoadingText.value = '发送中…'
    await props.api.sendEmailCode(email, altcha, 'change_email')
    message.success('验证码已发送到新邮箱')
    startEmailCooldown(props.cooldownSeconds)
  } catch (err) {
    if (isApiBusinessError(err)) {
      message.error(err.message)
    } else {
      message.error('网络异常,请稍后重试')
    }
  } finally {
    altchaRef.value?.reset()
    altchaPayload.value = ''
    isSendingEmailCode.value = false
  }
}

/**
 * 提交邮箱修改:带新邮箱 + 当前密码(已设密用户必填)+ 邮箱验证码请求后端
 * 成功后旧会话被后端吊销,需重新登录,这里仅刷新用户信息提示成功
 */
async function handleUpdateEmail() {
  if (isUpdatingEmail.value) return
  isUpdatingEmail.value = true
  try {
    const currentPwd = hasPassword.value ? emailForm.value.currentPassword : null
    await props.api.updateEmail(emailForm.value.newEmail, emailForm.value.emailCode, currentPwd)
    await props.refreshUser()
    emailLoadAttempt.value++
    isEmailDialogOpen.value = false
    message.success('邮箱已修改')
  } catch (err) {
    if (isApiBusinessError(err)) {
      message.error(err.message)
    } else {
      message.error('网络异常,请稍后重试')
    }
  } finally {
    isUpdatingEmail.value = false
  }
}

/**
 * 打开密码编辑对话框,清空表单。
 * 清空后清校验，空栏不能一打开就红。
 */
function openPasswordDialog() {
  passwordForm.value = { currentPassword: '', newPassword: '', confirmPassword: '' }
  isPasswordDialogOpen.value = true
  void nextTick(() => passwordFormRef.value?.clearValidate())
}

/**
 * 提交密码修改:EForm 校验通过后按是否已有密码携带当前密码。
 * 首次设置场景传 null 让后端跳过旧密码校验
 */
async function handleChangePassword() {
  // EForm 已通过校验；仅阻止请求期间重复提交。
  if (isUpdatingPassword.value) return
  isUpdatingPassword.value = true
  try {
    const currentPwd = hasPassword.value ? passwordForm.value.currentPassword : null
    await props.api.changePassword(currentPwd, passwordForm.value.newPassword)
    await props.refreshUser()
    isPasswordDialogOpen.value = false
    message.success(hasPassword.value ? '密码已修改' : '密码已设置')
  } catch (err) {
    if (isApiBusinessError(err)) {
      message.error(err.message)
    } else {
      message.error('网络异常,请稍后重试')
    }
  } finally {
    isUpdatingPassword.value = false
  }
}
</script>

<template>
  <div class="flex flex-col gap-6">
    <EAccountSummary
      :name="user?.username ?? '-'"
      :description="emailDisplay"
      :role="user?.created_at ? '注册于 ' + formatDate(user.created_at) : undefined"
    />
    <ECard title="账号信息" class="gap-4 shadow-none">
      <ESettingsRow label="用户 ID" :description="user?.uuid ?? '-'" />
      <ESeparator />
      <ESettingsRow label="用户名" :description="user?.username ?? '-'">
        <EButton variant="outline" size="sm" aria-label="修改用户名" @click="openUsernameDialog">修改</EButton>
      </ESettingsRow>
      <ESeparator />
      <ESettingsRow label="邮箱" :description="emailDisplay">
        <div class="flex shrink-0 items-center gap-2">
          <EButton v-if="emailLoadFailed" variant="ghost" size="sm" @click="emailLoadAttempt++">重试</EButton>
          <EButton variant="outline" size="sm" :aria-label="user?.email ? '修改邮箱' : '绑定邮箱'" @click="openEmailDialog">{{ user?.email ? '修改' : '绑定' }}</EButton>
        </div>
      </ESettingsRow>
    </ECard>

    <ECard title="安全" class="gap-4 shadow-none">
      <ESettingsRow label="密码" :description="hasPassword ? '已设置' : '未设置'">
        <EButton variant="outline" size="sm" :aria-label="hasPassword ? '修改密码' : '设置密码'" @click="openPasswordDialog">{{ hasPassword ? '修改' : '设置' }}</EButton>
      </ESettingsRow>
    </ECard>

    <EFormDialog v-model:open="isUsernameDialogOpen" title="修改用户名" size="420px"
      :loading="isUpdatingUsername" confirm-text="确定" :form="usernameFormId">
      <EForm :id="usernameFormId" ref="usernameFormRef" :model="usernameForm" :rules="usernameRules" label-position="top" @submit="handleUpdateUsername">
        <EFormItem label="新用户名" prop="username" required>
          <EInput v-model="usernameForm.username" placeholder="4-20 位字母、数字或下划线" :maxlength="USERNAME_MAX_LENGTH" />
        </EFormItem>
      </EForm>
    </EFormDialog>

    <EFormDialog v-model:open="isEmailDialogOpen" title="修改邮箱" size="420px"
      :loading="isUpdatingEmail" confirm-text="确定" :form="emailFormId">
      <EForm :id="emailFormId" ref="emailFormRef" :model="emailForm" :rules="emailRules" label-position="top" @submit="handleUpdateEmail">
        <EFormItem label="新邮箱" prop="newEmail" required>
          <EInput v-model="emailForm.newEmail" type="email" placeholder="请输入新邮箱" :maxlength="254" />
        </EFormItem>
        <!-- 已设置密码的账户必须当前密码再认证;未设密账户无需出示 -->
        <EFormItem v-if="hasPassword" label="当前密码" prop="currentPassword" required>
          <EInput
            v-model="emailForm.currentPassword"
            type="password"
            placeholder="请输入当前密码以确认身份"
            show-password
            :maxlength="CURRENT_PASSWORD_MAX_LENGTH"
          />
        </EFormItem>
        <component :is="altchaWidget" ref="altchaRef" v-model="altchaPayload" />
        <EFormItem label="邮箱验证码" prop="emailCode" required>
          <p class="mb-2 text-sm text-muted-foreground">验证码将发送到上方填写的新邮箱</p>
          <div class="flex gap-2">
            <EInput v-model="emailForm.emailCode" placeholder="请输入验证码" class="flex-1" :maxlength="8" />
            <EButton
              type="button"
              variant="outline"
              :disabled="emailCodeCooldown > 0 || isSendingEmailCode"
              :loading="isSendingEmailCode"
              @click="handleSendEmailCode"
            >
              {{
                emailCodeCooldown > 0
                  ? `${emailCodeCooldown}s`
                  : isSendingEmailCode
                    ? sendCodeLoadingText
                    : '获取验证码'
              }}
            </EButton>
          </div>
        </EFormItem>
      </EForm>
    </EFormDialog>

    <EFormDialog v-model:open="isPasswordDialogOpen" :title="hasPassword ? '修改密码' : '设置密码'" size="420px"
      :loading="isUpdatingPassword" confirm-text="确定" :form="passwordFormId">
      <EForm :id="passwordFormId" ref="passwordFormRef" :model="passwordForm" :rules="passwordRules" label-position="top" @submit="handleChangePassword">
        <EPasswordFields :policy="passwordPolicy" v-model:password="passwordForm.newPassword" v-model:confirm-password="passwordForm.confirmPassword"
          v-model:current-password="passwordForm.currentPassword" password-prop="newPassword" :require-current-password="hasPassword" />
      </EForm>
    </EFormDialog>
  </div>
</template>
