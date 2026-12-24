<script setup lang="ts">
import { ref } from 'vue'
import { demoUser as user } from './account'
import EAccountSettingsPanel from '../../src/auth/account-ui/EAccountSettingsPanel.vue'
import { EButton, ECard, ECardContent, ECardHeader, ECardTitle, ECardDescription, EInput, ELabel, ESeparator } from '../../src/core'

defineProps<{ path: string; title: string }>()
const editing = ref('')
const draft = ref('')
</script>

<template>
  <template v-if="path === '/keys'">
    <ECard>
      <ECardHeader>
        <ECardTitle class="flex items-center justify-between">
          当前凭证
          <EButton variant="outline" size="sm" disabled>重置密钥</EButton>
        </ECardTitle>
        <ECardDescription>本地预览不提供真实凭证。</ECardDescription>
      </ECardHeader>
      <ECardContent class="space-y-4">
        <ELabel for="base-url">服务地址（base_url）</ELabel>
        <EInput id="base-url" readonly model-value="https://example.invalid:443/api/" />
        <ELabel for="access-key">Access Key</ELabel>
        <EInput id="access-key" readonly model-value="••••••••••••••••" />
        <p class="text-sm text-muted-foreground">完整值仅在创建或重置时展示一次。</p>
        <ESeparator />
        <div class="grid gap-4 text-sm sm:grid-cols-2">
          <div>创建时间<p class="text-muted-foreground">2026-10-24 12:30</p></div>
          <div>最后使用<p class="text-muted-foreground">2026-12-19 15:02</p></div>
        </div>
      </ECardContent>
    </ECard>
    <ECard>
      <ECardHeader><ECardTitle>凭证说明与安全规范</ECardTitle></ECardHeader>
      <ECardContent class="text-sm text-muted-foreground">密钥仅供 SDK 调用。请勿将其提交到代码仓库或发送给他人。</ECardContent>
    </ECard>
  </template>
  <EAccountSettingsPanel v-else :title="title" :user="user" :email="user.email"
    @edit="editing = editing === $event ? '' : $event; draft = user.username">
    <template #username>
      <form v-if="editing === 'username'" class="flex gap-2" @submit.prevent="user.username = draft.trim(); editing = ''">
        <EInput v-model="draft" aria-label="新用户名" maxlength="32" required />
        <EButton type="submit" :disabled="!draft.trim()">预览</EButton>
        <EButton type="button" variant="outline" @click="editing = ''">取消</EButton>
      </form>
    </template>
    <template v-for="key in ['email', 'password']" :key="key" #[key]>
      <p v-if="editing === key" role="status" class="text-muted-foreground">预览环境未接入身份验证，无法修改{{ key === 'email' ? '邮箱' : '密码' }}。</p>
    </template>
  </EAccountSettingsPanel>
</template>
