<script setup lang="ts">
import { computed } from 'vue'
import { EButton, ECard, ECardTitle, ECardHeader, ECardDescription, ECardContent, ELabel, EInput } from '../../src/core'

const props = defineProps<{ path: string }>()
const login = computed(() => props.path === '/login')
const title = computed(() => login.value ? '登录' : props.path === '/register' ? '注册' : '重置密码')
</script>

<template>
  <main class="grid min-h-svh place-content-center gap-6 bg-muted/30 px-4 py-10">
    <a href="#/" class="text-center text-2xl font-semibold text-primary">QuantZone</a>
    <ECard class="w-[min(25rem,calc(100vw-2rem))]">
      <ECardHeader>
        <ECardTitle class="text-2xl">{{ title }}</ECardTitle>
        <ECardDescription>{{ login ? '使用注册邮箱登录 QuantZone' : '使用邮箱验证码完成' + title }}</ECardDescription>
      </ECardHeader>
      <ECardContent class="grid gap-4">
        <ELabel for="email">邮箱</ELabel>
        <EInput id="email" placeholder="请输入邮箱" type="email" disabled />
        <template v-if="!login">
          <ELabel for="code">验证码</ELabel>
          <div class="flex gap-2">
            <EInput id="code" placeholder="邮箱验证码" disabled />
            <EButton variant="outline" disabled>发送验证码</EButton>
          </div>
        </template>
        <ELabel for="password">{{ login ? '密码' : '设置密码' }}</ELabel>
        <EInput id="password" placeholder="请输入密码" type="password" disabled />
        <a v-if="login" class="text-sm text-primary" href="#/forgot-password">忘记密码？</a>
        <EButton disabled>{{ title }}</EButton>
        <a class="text-center text-sm text-primary" :href="login ? '#/register' : '#/login'">{{ login ? '还没有账号？立即注册' : '返回登录' }}</a>
        <p class="text-center text-xs text-muted-foreground">仅预览界面，不收集账号信息</p>
        <EButton variant="outline" as-child><a href="#/dashboard">查看控制台示例</a></EButton>
      </ECardContent>
    </ECard>
  </main>
</template>
