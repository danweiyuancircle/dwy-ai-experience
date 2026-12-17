<!--
  @dwydev/eui/admin 全屏预览宿主
  模拟「登录后」控制台：壳 + modules 菜单;用户菜单经 header-extra 插槽
  由宿主自行组装(0.2.0 起不再内置 chrome,与 quant-cloud 用法一致)。
  不依赖业务鉴权,用户信息用本地 mock。
-->
<script setup lang="ts">
import { version } from '../../../../eui/package.json'
import { displayName as userName } from './ESettings.vue'
import { computed } from 'vue'
import { adminExamples } from '../../data/admin-catalog'
import { useRoute, useRouter } from 'vue-router'
import {
  BarChart3,
  Blocks,
  Activity,
  SlidersHorizontal,
  KeyRound,
  LayoutDashboard,
  LogOut,
  Settings,
  User,
  Users,
} from 'lucide-vue-next'
import { EBadge, EDropdown } from '@dwydev/eui'
import {
  EAdminShell,
  asMenuIcon,
  createAdminShell,
  defineAdminModule,
} from '@dwydev/eui/admin'

const router = useRouter()
const route = useRoute()
const documentation = computed(() => {
  const doc = route.query.doc
  return typeof doc === 'string' && adminExamples.some(scene => Object.hasOwn(scene.components, doc))
    ? '/eadmin/' + doc : '/eadmin'
})

/**
 * 仅用 createAdminShell 产菜单/props；路由由 router 嵌套 children 提供
 * （与 quant-cloud 扁平 routes 模式不同，方便 playground 单入口预览）
 */
const { shellProps } = createAdminShell({
  title: 'Demo Admin',
  logoTo: '/admin/dashboard',
  collapsedStorageKey: 'playground:dwy-admin:collapsed',
  pageHero: true,
  modules: [
    defineAdminModule({
      id: 'dashboard',
      order: 10,
      menu: {
        key: '/admin/dashboard',
        label: '数据概览',
        icon: asMenuIcon(LayoutDashboard),
      },
      routes: [],
    }),
    defineAdminModule({
      id: 'ops',
      order: 20,
      menu: {
        key: 'group-ops',
        label: '运营',
        icon: asMenuIcon(Users),
        children: [
          { key: '/admin/ops/users', label: '用户列表' },
          { key: '/admin/ops/members', label: '成员管理' },
          { key: '/admin/ops/import', label: '数据导入' },
          { key: '/admin/ops/plans', label: '套餐管理' },
        ],
      },
      routes: [],
    }),
    defineAdminModule({
      id: 'quota',
      order: 30,
      menu: {
        key: '/admin/quota',
        label: '用量统计',
        icon: asMenuIcon(BarChart3),
      },
      routes: [],
    }),
    defineAdminModule({
      id: 'keys',
      order: 40,
      menu: {
        key: '/admin/keys',
        label: 'API Key',
        icon: asMenuIcon(KeyRound),
      },
      routes: [],
    }),
    defineAdminModule({
      id: 'config',
      order: 45,
      menu: { key: '/admin/config', label: '配置中心', icon: asMenuIcon(SlidersHorizontal) },
      routes: [],
    }),
    defineAdminModule({
      id: 'feedback',
      order: 55,
      menu: { key: '/admin/feedback', label: '状态与反馈', icon: asMenuIcon(Activity) },
      routes: [],
    }),
    defineAdminModule({
      id: 'catalog',
      order: 60,
      menu: { key: '/admin/components', label: '组件索引', icon: asMenuIcon(Blocks) },
      routes: [],
    }),
    defineAdminModule({
      id: 'settings',
      order: 50,
      menu: {
        key: '/admin/settings',
        label: '个人设置',
        icon: asMenuIcon(Settings),
      },
      routes: [],
    }),
  ],
})

/** 退出登录:预览回门户首页 */
function onLogout() {
  router.push('/')
}
</script>

<template>
  <div class="h-screen w-screen overflow-hidden bg-background">
    <EAdminShell v-bind="shellProps">
      <template #header-center>
        <span class="hidden text-xs text-muted-foreground md:inline">
          @dwydev/eui/admin {{ version }}
        </span>
      </template>
      <template #header-extra>
        <RouterLink :to="documentation" class="text-sm underline-offset-4 hover:underline">返回文档</RouterLink>
        <EBadge variant="outline" class="mr-1 gap-1 text-xs">
          预览
        </EBadge>
        <!-- 用户菜单由宿主组装(示例);真实业务在此接 auth store 的用户下拉 -->
        <EDropdown
          :items="[
            { key: 'profile', label: '个人设置', icon: User },
            { key: 'logout', label: '退出登录', icon: LogOut },
          ]"
          @select="(key: string) => key === 'logout' ? onLogout() : router.push('/admin/settings')"
        >
          <button
            type="button"
            :aria-label="userName + '的账户菜单'"
            class="inline-flex items-center gap-2 rounded-md px-2 py-1.5 text-sm hover:bg-muted"
          >
            <span
              class="inline-flex size-6 items-center justify-center rounded-full bg-primary/10 text-xs font-medium text-primary"
            >
              {{ Array.from(userName)[0] }}
            </span>
            <span class="hidden max-w-32 truncate sm:block">{{ userName }}</span>
          </button>
        </EDropdown>
      </template>
    </EAdminShell>
  </div>
</template>
