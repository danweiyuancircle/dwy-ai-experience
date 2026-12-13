<script setup lang="ts">
import { adminExamples } from '../../data/admin-catalog'
import EFeedbackDemo from './EFeedbackDemo.vue'
import EDemoBlock from '../../components/DemoBlock.vue'
import EDashboard from './EDashboard.vue'
import dashboard from './EDashboard.vue?raw'
import shell from './AdminDemoHost.vue?raw'
import records from './ERecordScenario.vue?raw'
import ERecords from './ERecordScenario.vue'

</script>

<template>
  <div class="max-w-5xl space-y-4">
    <ETypography variant="h3" as="h1">管理系统 · Admin Kit</ETypography>
    <nav class="flex flex-wrap items-center gap-x-4 gap-y-2 text-sm">
      <EButton as-child><RouterLink to="/admin/dashboard">打开完整后台</RouterLink></EButton>
      <RouterLink to="/admin/components" class="underline">管理组件索引</RouterLink>
      <RouterLink to="/admin/config" class="underline">配置中心</RouterLink>
      <RouterLink to="/templates" class="underline">分页列表、数据分析与设置模板</RouterLink>
      <RouterLink to="/auth-web" class="underline">管理员登录</RouterLink>
    </nav>
    <ETypography variant="muted">点击组件查看交互、用法与源码。当前工作区共 {{ adminExamples.reduce((count, scene) => count + Object.keys(scene.components).length, 0) }} 个管理组件。</ETypography>
    <div class="divide-y rounded-xl border">
      <div v-for="example in adminExamples" :key="example.view" class="grid items-start gap-2 p-3 sm:grid-cols-[8rem_1fr]">
        <ETypography variant="small" class="py-2">{{ example.group }}</ETypography>
        <div class="flex flex-wrap gap-1">
          <EButton v-for="([title], name) in example.components" :key="name" variant="ghost" size="sm" as-child>
            <RouterLink :to="'/admin-kit/' + name">{{ title }}</RouterLink>
          </EButton>
        </div>
      </div>
    </div>
    <EDemoBlock page title="应用骨架" description="createAdminShell 与 defineAdminModule 装配菜单，EAdminShell 管理侧栏、面包屑和页面标题。" :code="shell">
      <ETypography variant="muted">完整预览由 Vue Router 子路由承载。点击顶栏“返回文档”退出。</ETypography>
    </EDemoBlock>
    <ETypography variant="muted">分页查询用 usePagedList 管理请求状态，EPageTable 接收数据和分页参数。普通宽表默认横滑，内容型列表可选 mobileLayout="stack"。需要在确认后执行异步操作并统一提示时使用 confirmThen。</ETypography>
    <EDemoBlock page title="数据概览" description="EDataOverview 组合 EMetricSection、EMetricGrid、EStatCard 与 EActionLinkCard。指标和快捷入口共用 EOverviewCard。" :code="dashboard">
      <EDashboard />
    </EDemoBlock>
    <EDemoBlock page title="记录与详情" description="ERecordBoard、ERecordPeriod、ERecordMetric、ERecordProfile 和 EPageTable。" :code="records">
      <ERecords />
    </EDemoBlock>
    <EDemoBlock page title="请求反馈" description="ERequestFeedback 只负责呈现状态，重试事件交给宿主。这里可以手动切换预览。">
      <EFeedbackDemo />
    </EDemoBlock>
  </div>
</template>
