<script setup lang="ts">
import { ref, onUnmounted } from 'vue'
import { useRouter } from 'vue-router'
import { ArrowLeft, CodeXml, LogIn } from 'lucide-vue-next'
import { EButton } from '../../src/core'
import { EAdminShell } from '../../src/admin'
import { EAdminLogin } from '../../src/auth'

defineEmits<{ source: [] }>()
const router = useRouter()
const login = ref(false)
const menu = [{ key: '/example/team', label: '成员' }, { key: '/example/settings', label: '设置' }]
// 只在此示例内挂载路由，避免后台的 router-view 再次渲染门户。
const removeTeam = router.addRoute({
  path: menu[0].key, component: () => import('../EBizAdmin.vue'), props: { listOnly: true },
  meta: { title: '团队成员', breadcrumb: [{ label: '工作空间' }, { label: '成员' }] },
})
const removeSettings = router.addRoute({
  path: menu[1].key, component: () => import('../ESettingsForm.vue'),
  meta: { title: '个人设置', pageWidth: 'narrow' },
})
const ready = ref(false)
router.replace(menu[0].key).then(() => { ready.value = true })
onUnmounted(() => { removeTeam(); removeSettings() })
const auth = { async login(): Promise<never> { throw new Error('仅展示布局，未接入认证服务') } }
</script>

<template>
  <template v-if="login">
    <EButton class="fixed top-4 left-4" variant="outline" @click="login = false"><ArrowLeft />返回后台</EButton>
    <fieldset disabled inert>
      <EAdminLogin brand="登录页预览 · 仅展示" :auth="auth" home-path="/example/team" login-path="/example/login" />
    </fieldset>
  </template>
  <EAdminShell v-else-if="ready" title="团队空间" :menu-items="menu" logo-to="" collapsed-storage-key="eui-demo-shell">
    <template #header-extra>
      <EButton as-child variant="ghost" size="sm"><a href="#/play/extra/catalog"><ArrowLeft />目录</a></EButton>
      <EButton variant="ghost" size="icon-sm" aria-label="查看源码" @click="$emit('source')"><CodeXml /></EButton>
      <EButton variant="outline" size="sm" @click="login = true"><LogIn />登录预览</EButton>
    </template>
  </EAdminShell>
</template>
