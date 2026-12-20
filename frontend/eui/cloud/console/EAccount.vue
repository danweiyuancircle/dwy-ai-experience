<script setup lang="ts">
import { ref } from 'vue'
import { EButton, ECard, ECardContent, ECardHeader, ECardTitle, ECardDescription, EInput, ELabel, ESeparator } from '../../src/blue'

defineProps<{ path: string }>()
const editing = ref('')
const username = ref('Cloud Demo')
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
  <template v-else>
    <div class="flex items-center gap-4">
      <span class="grid size-14 shrink-0 place-content-center rounded-full bg-primary/10 text-xl font-semibold text-primary">{{ username.slice(0, 1) }}</span>
      <div class="min-w-0"><strong class="break-all">{{ username }}</strong><p class="text-sm text-muted-foreground">注册于 2026-10-24</p></div>
    </div>
    <ECard v-for="section in [
      { title: '账号信息', fields: [{ name: '用户 ID', value: 'demo-10001' }, { name: '用户名', value: username }, { name: '邮箱', value: 'demo@example.invalid' }] },
      { title: '安全', fields: [{ name: '密码', value: '已设置' }] },
    ]" :key="section.title">
      <ECardHeader><ECardTitle>{{ section.title }}</ECardTitle></ECardHeader>
      <ECardContent class="divide-y text-sm">
        <div v-for="field in section.fields" :key="field.name" class="space-y-3 py-4 first:pt-0 last:pb-0">
          <div class="flex items-center justify-between gap-3">
            <div class="min-w-0">{{ field.name }}<p class="mt-1 break-all text-muted-foreground">{{ field.value }}</p></div>
            <EButton v-if="field.name !== '用户 ID'" variant="outline" size="sm" :aria-label="'修改' + field.name"
              @click="editing = editing === field.name ? '' : field.name; draft = username">{{ editing === field.name ? '取消' : '修改' }}</EButton>
          </div>
          <template v-if="editing === field.name">
            <form v-if="field.name === '用户名'" class="flex gap-2" @submit.prevent="username = draft.trim(); editing = ''">
              <EInput v-model="draft" aria-label="新用户名" maxlength="32" required />
              <EButton type="submit" :disabled="!draft.trim()">预览</EButton>
            </form>
            <p v-else role="status" class="text-muted-foreground">预览环境未接入身份验证，无法修改{{ field.name }}。</p>
          </template>
        </div>
      </ECardContent>
    </ECard>
  </template>
</template>
