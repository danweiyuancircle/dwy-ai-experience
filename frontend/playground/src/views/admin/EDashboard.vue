<script setup lang="ts">
import EAnalytics from './EAnalytics.vue'
import { EDataOverview } from '@dwydev/eui/admin/components'

const sections = [
  { title: '账户', metrics: [{ title: '用户总数', value: 46, to: '/admin/ops/users' }, { title: '已启用', value: 31 }, { title: '已停用', value: 15 }] },
]
const links = [
  { title: '用户列表', description: '按状态筛选和管理账户', to: '/admin/ops/users' },
  { title: '用量统计', description: '对照每日请求与失败次数', to: '/admin/quota' },
  { title: '个人设置', description: '修改本地显示偏好', to: '/admin/settings' },
]
</script>

<template>
  <EDataOverview :sections="sections" :links="links" note="示例数据。各页面独立演示，不连接业务系统。">
    <EAnalytics summary-only />
  </EDataOverview>
</template>
