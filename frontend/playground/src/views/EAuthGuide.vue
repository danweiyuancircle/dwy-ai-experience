<script setup lang="ts">
import { EAdminLogin, createAdminAuthApi, createAdminSession } from '@dwydev/eui/auth'
import EDemoBlock from '../components/DemoBlock.vue'

// 只展示组件外观。禁止向未配置管理后端的文档站提交凭据。
const session = createAdminSession(createAdminAuthApi({ baseURL: '/api/admin' }))
const example = `<script setup lang="ts">
import { useRouter } from 'vue-router'
import { EAdminLogin, createAdminAuthApi, createAdminSession } from '@dwydev/eui/auth'

const router = useRouter()
const api = createAdminAuthApi({ baseURL: '/api/admin' })
const session = createAdminSession(api)
<\/script>

<template>
  <EAdminLogin :auth="session" brand="管理后台" home-path="/admin" login-path="/login"
  @authenticated="(_, path) => router.replace(path)" />
</template>`
</script>

<template>
  <div class="max-w-4xl space-y-4">
    <ETypography variant="h3" as="h1">EAuth</ETypography>
    <EDemoBlock page title="管理员登录" description="只读预览，不输入或提交凭据。接入时配置同源管理 API 和站内回跳路径。" :code="example">
      <div inert><EAdminLogin class="min-h-0" :auth="session" brand="DWY Admin" home-path="/admin" login-path="/login" /></div>
    </EDemoBlock>
    <ETypography variant="h4" as="h2">会话生命周期</ETypography>
    <ETypography>页面刷新后调用 session.restore()，由服务端校验 HttpOnly Cookie。登录成功后再跳转，业务接口返回 401 时调用 session.invalidate()。</ETypography>
    <ETypography>退出时等待 session.logout() 完成，失败时保留身份和重试入口。管理员会话与普通用户会话分开。</ETypography>
    <ETypography variant="h4" as="h2">用户账户与密钥</ETypography>
    <ETypography>用户站从 @dwydev/eui/auth/account 引入登录、注册、密码重置和个人设置页面，按应用传入登录接口、密码策略、品牌与协议。密钥管理从 @dwydev/eui/auth/api-key 引入，管理凭据单独授权。</ETypography>
  </div>
</template>
