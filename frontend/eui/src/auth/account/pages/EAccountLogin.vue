<!--
  EAccountLogin 邮箱密码登录页(独立路由 /login)
  仅密码登录:邮箱 + 密码 + 忘记密码链接
  辅助入口:卡片底部「立即注册」跳到 /register
  外壳使用 EAuthShell，主按钮走 EUI primary（与全站入口色一致）
-->
<script setup lang="ts">
import { ECard, EForm, EFormItem, EInput, EButton } from '../../../index'
import { onMounted, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { useMessage } from '../../../index'
import { isApiBusinessError, useFormPersist } from '../../../kit'
import EAuthCardHeader from '../components/EAuthCardHeader.vue'
import EAuthShell from '../components/EAuthShell.vue'
import { EMAIL_PATTERN } from '../model/constants'

// 内联 type:跨文件 interface 在 Vue SFC defineProps 中可能丢失字段,统一在每页面内联声明
import type { AccountBrand, AuthenticatedHook } from '../model/types'

const props = defineProps<AccountBrand & {

  onAuthenticated: AuthenticatedHook
  registerPath: string
  forgotPasswordPath: string
  passwordLogin: (credentials:{account:string;password:string}) => Promise<{data:{access_token:string}}>
}>()

const router = useRouter()
const route = useRoute()
const message = useMessage()

// 刷新后自动回填邮箱（密码字段在 useFormPersist 内置敏感清单内，默认不持久）
const { form: pwdForm, reset: resetPwdForm } = useFormPersist(props.namespace + ':auth:email-login', { email: '', password: '' })
const pwdRules = {
  email: [
    { required: true, message: '请输入邮箱' },
    { pattern: EMAIL_PATTERN, message: '请输入有效的邮箱地址' },
  ],
  password: [{ required: true, message: '请输入密码' }],
}
const isPwdLoading = ref(false)

// 注册页因 EMAIL_EXISTS 跳回时,把邮箱通过 query 带回来预填
onMounted(() => {
  const email = route.query.email
  if (typeof email === 'string') pwdForm.value.email = email
})


/**
 * 把后端响应的 access_token 通过钩子写入调用方 auth store
 *
 * SDK 签名密钥 sign_secret 不在登录通道下发,用户在 API Key 页主动创建/重置时获取。
 *
 * @param response 后端返回的原始响应(蛇形命名)
 */
async function finishLogin(response: { access_token: string }) {
  await props.onAuthenticated({ accessToken: response.access_token })
}

/**
 * 跳转到注册页(用 router.push 避免 router-link 跨文件类型问题)
 */
function gotoRegister() {
  router.push(props.registerPath)
}

/**
 * 密码登录提交
 * @param values EForm 提交的字段集合(含 email / password)
 */
async function handlePwdLogin(values: Record<string, unknown>) {
  isPwdLoading.value = true
  try {
    const response = await props.passwordLogin({
      account: values.email as string,
      password: values.password as string,
    })
    await finishLogin(response.data)
    resetPwdForm()
  } catch (err) {
    if (isApiBusinessError(err)) {
      message.error(err.message)
    } else {
      message.error('网络异常,请稍后重试')
    }
  } finally {
    isPwdLoading.value = false
  }
}
</script>

<template>
  <EAuthShell :brand-name="brandName" :logo-src="logoSrc" :home-path="homePath">
    <ECard class="w-full min-w-0 border border-border py-4 shadow-sm sm:py-8">
      <EAuthCardHeader title="登录" :description="`使用注册邮箱登录${brandName}`" />

      <EForm :model="pwdForm" :rules="pwdRules" label-position="top" @submit="handlePwdLogin">
        <EFormItem label="邮箱" prop="email" required>
          <EInput
            v-model="pwdForm.email"
            name="email"
            autocomplete="email"
            placeholder="请输入邮箱"
            :maxlength="254"
          />
        </EFormItem>
        <EFormItem label="密码" prop="password" required>
          <EInput
            v-model="pwdForm.password"
            name="password"
            autocomplete="current-password"
            type="password"
            placeholder="请输入密码"
            show-password
            :maxlength="128"
          />
        </EFormItem>
        <!-- 窄屏右对齐会被裁成「忘」；左对齐保证全文可见 -->
        <p class="mb-4">
          <router-link :to="forgotPasswordPath" class="text-sm text-primary hover:underline">
            忘记密码？
          </router-link>
        </p>
        <EButton type="submit" class="w-full" :loading="isPwdLoading">
          登录
        </EButton>

        <div class="mt-6 text-center text-sm text-muted-foreground">
          还没有账号?
          <EButton type="button" variant="link" class="ml-1 h-auto p-0" @click="gotoRegister">
            立即注册
          </EButton>
        </div>
      </EForm>
    </ECard>
  </EAuthShell>
</template>
