<script setup lang="ts">
import { computed, defineAsyncComponent, ref, watch } from 'vue'
import { useDark, useEventListener } from '@vueuse/core'
import { ChartNoAxesCombined, Moon, Sun } from 'lucide-vue-next'
import { demoRoles, demoUser, resetDemoUser } from './console/account'
import { EAccountMenu, EAdminLayout, EButton, type EAdminMenuItem } from '../src/core'
import { adminDetail, adminMenu } from './admin/menu'
import { consoleMenu } from './console/menu'
import { sitePaths } from './site/pages'

const ESite = defineAsyncComponent(() => import('./site/ESite.vue'))
const EAdmin = defineAsyncComponent(() => import('./admin/EAdmin.vue'))
const EConsole = defineAsyncComponent(() => import('./console/EConsole.vue'))
const dark = useDark({ storageKey: 'eui-cloud-mode', initialValue: 'light' })
const hash = ref(location.hash)
useEventListener(window, 'hashchange', () => { hash.value = location.hash })
const path = computed(() => {
  const url = hash.value.slice(1).split('?')[0] || '/'
  if (url === '/admin/dashboard') return '/dashboard'
  if (url === '/payments' || url === '/bills') return '/orders'
  if (/^\/factors\/\d+$/.test(url)) return '/factors/all'
  return url
})
const admin = computed(() => path.value.startsWith('/admin'))
// 管理员也能浏览自己的控制台；只有显式切换身份才隐藏管理入口。
const administrator = ref(false)
watch(admin, value => { if (value) administrator.value = true }, { immediate: true })
function switchRole(role: string) {
  administrator.value = role === 'admin'
  location.hash = administrator.value ? '/admin' : '/dashboard'
}
function openSettings() { location.hash = '/settings' }
function logout() {
  administrator.value = false
  resetDemoUser()
  location.hash = '/login'
}
const link = <T extends { title: string; url: string }>(item: T) => ({ ...item, url: '#' + item.url })
const menu = computed<EAdminMenuItem[]>(() => (administrator.value || admin.value ? [...consoleMenu, ...adminMenu] : consoleMenu)
  .map(item => item.children ? { ...item, children: item.children.map(link) } : link(item)))
const active = computed(() => {
  if (path.value.startsWith('/admin/active-users') || path.value === '/admin/overview') return '#/admin'
  if (path.value.startsWith('/admin/users/')) return '#/admin/users'
  if (path.value.startsWith('/admin/factor-groups/') || path.value === '/admin/factor-catalog') return '#/admin/factor-groups'
  return '#' + path.value
})
const page = computed(() => {
  if (path.value === '/settings') return '个人设置'
  const leaf = menu.value.flatMap(item => item.children ?? [item]).find(item => item.url === active.value)
  if (!leaf) return
  if (path.value.startsWith('/admin/active-users')) return '日活用户'
  if (path.value === '/admin/factor-groups/catalog' || path.value === '/admin/factor-catalog') return '因子目录'
  return adminDetail(path.value)?.title ?? leaf.title
})
watch([path, page], () => {
  document.title = [page.value, 'QuantZone Cloud'].filter(Boolean).join(' · ')
  if (!page.value) window.scrollTo(0, 0)
}, { immediate: true })
</script>

<template>
  <template v-if="sitePaths.includes(path)">
    <slot name="portal" />
    <ESite :path="path" />
  </template>
  <EAdminLayout v-else-if="page" title="QuantZone" home="#/" :menu="menu" :active="active" :page="page">
    <template #logo>
      <span class="grid size-8 shrink-0 place-items-center rounded-lg bg-sidebar-primary text-sidebar-primary-foreground"><ChartNoAxesCombined class="size-5" /></span>
    </template>
    <template #header>
      <slot name="portal" />
      <EButton variant="ghost" size="icon-sm" aria-label="切换明暗主题" @click="dark = !dark"><Sun v-if="dark" /><Moon v-else /></EButton>
    </template>
    <template #footer>
      <EAccountMenu :name="demoUser.username" :email="demoUser.email" :roles="demoRoles"
        :current-role="administrator ? 'admin' : 'user'" @switch-role="switchRole"
        @settings="openSettings" @logout="logout" />
    </template>
    <EAdmin v-if="admin" :path="path" :title="page" />
    <EConsole v-else :key="hash" :path="path" :title="page" />
  </EAdminLayout>
  <div v-else class="p-8"><slot name="portal" />未找到页面 · <a class="text-primary" href="#/">返回首页</a></div>
</template>
