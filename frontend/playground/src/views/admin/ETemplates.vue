<script setup lang="ts">
import { ref } from 'vue'
import { templates } from '../../data/nav-config'
import EDemoBlock from '../../components/DemoBlock.vue'
import EUsers from './AdminUsersDemo.vue'
import EAnalytics from './EAnalytics.vue'
import ESettings from './ESettings.vue'
import list from './AdminUsersDemo.vue?raw'
import analytics from './EAnalytics.vue?raw'
import settings from './ESettings.vue?raw'

const examples = {
  '/admin/ops/users': { component: EUsers, code: list, description: '按姓名和状态筛选，操作前确认。' },
  '/admin/quota': { component: EAnalytics, code: analytics, description: '摘要与曲线共用时间范围，明细按日期对齐。' },
  '/admin/settings': { component: ESettings, code: settings, description: '修改显示名称或切换通知偏好，设置仅保存到当前浏览器。' },
}
const tabs = templates.map(item => ({
  key: item.path, label: item.name, slot: 'tab-' + item.path, ...examples[item.path],
}))
const active = ref(tabs[0].key)
</script>

<template>
  <div class="mx-auto max-w-5xl">
    <ETypography variant="h3" as="h1" class="mb-6">页面模板</ETypography>
    <ETabs v-model="active" :items="tabs">
      <template v-for="item in tabs" :key="item.key" #[item.slot]>
        <EDemoBlock page :title="item.label" :description="item.description" :code="item.code">
          <template #actions>
            <EButton variant="link" size="sm" as-child><RouterLink :to="item.key">完整后台 →</RouterLink></EButton>
          </template>
          <component :is="item.component" />
        </EDemoBlock>
      </template>
    </ETabs>
  </div>
</template>
