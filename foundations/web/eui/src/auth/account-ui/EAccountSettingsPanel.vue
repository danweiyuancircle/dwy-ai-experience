<script setup lang="ts">
import { computed } from 'vue'
import { EAvatar, EButton, ECard, ECardContent, EPageHeader } from '../../core'
import { useBlueLocale } from '../../core/locale'
import { formatDate } from '../../kit'
import type { SettingsUser } from '../account/model/types'

/** 账号页只接收当前身份的资料。完整邮箱独立加载，undefined 表示加载中，null 表示未绑定。 */
const props = defineProps<{ title?: string; user: SettingsUser | null; email?: string | null; failed?: boolean }>()
const emit = defineEmits<{ edit: [field: 'username' | 'email' | 'password']; retry: [] }>()
const { t, locale } = useBlueLocale()
const sections = computed(() => {
  const { user, email, failed } = props
  const edit = t('修改', 'Edit')
  const unset = t('未设置', 'Not set')
  return [
    { title: t('账号信息', 'Account information'), rows: [
      { key: 'uuid', name: t('用户 ID', 'User ID'), value: user?.uuid },
      { key: 'username', name: t('用户名', 'Username'), value: user?.username || unset, action: edit, label: t('修改用户名', 'Change username') },
      { key: 'email', name: t('邮箱', 'Email'),
        value: failed ? t('邮箱加载失败', 'Could not load email') : email === null ? t('未绑定', 'Not linked') : email ?? t('正在加载邮箱…', 'Loading email…'),
        action: user?.email ? edit : t('绑定', 'Link'), label: user?.email ? t('修改邮箱', 'Change email') : t('绑定邮箱', 'Link email') },
    ] },
    { title: t('安全', 'Security'), rows: [
      { key: 'password', name: t('密码', 'Password'), value: user?.has_password ? t('已设置', 'Set') : unset,
        action: user?.has_password ? edit : t('设置', 'Set'), label: user?.has_password ? t('修改密码', 'Change password') : t('设置密码', 'Set password') },
    ] },
  ] as const
})
</script>

<template>
  <div class="mx-auto grid w-full min-w-0 max-w-3xl grid-cols-1 gap-5">
    <EPageHeader v-if="title" :title="title" />
    <div class="flex min-w-0 items-center gap-4">
      <EAvatar size="lg" :fallback="user?.username?.slice(0, 1) || '—'" />
      <div class="min-w-0">
        <strong class="break-all">{{ user?.username || t('个人设置', 'Personal settings') }}</strong>
        <p v-if="user?.created_at" class="text-sm text-muted-foreground">{{ t('注册于 ' + formatDate(user.created_at), 'Registered on ' + new Date(user.created_at).toLocaleDateString(locale)) }}</p>
      </div>
    </div>
    <ECard v-for="section in sections" :key="section.title" :title="section.title">
      <ECardContent class="divide-y text-sm">
        <div v-for="row in section.rows" :key="row.key" class="space-y-3 py-4 first:pt-0 last:pb-0">
          <div class="flex items-center gap-3">
            <div class="min-w-0 flex-1">{{ row.name }}<p class="mt-1 break-all text-muted-foreground">{{ row.value }}</p></div>
            <EButton v-if="row.key === 'email' && failed" variant="ghost" size="sm" @click="emit('retry')">{{ t('重试', 'Retry') }}</EButton>
            <EButton v-if="row.key !== 'uuid'" variant="outline" size="sm" :aria-label="row.label" @click="emit('edit', row.key)">{{ row.action }}</EButton>
          </div>
          <slot :name="row.key" />
        </div>
      </ECardContent>
    </ECard>
  </div>
</template>
