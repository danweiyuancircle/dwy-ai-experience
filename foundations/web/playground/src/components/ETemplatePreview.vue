<script setup lang="ts">
import { ELineChart } from '@dwydev/eui/charts'

defineProps<{
  /** 模板的完整后台路由。缩略图不挂载第二份路由或表单逻辑。 */
  path: string
}>()
</script>

<template>
  <div inert aria-hidden="true" class="aspect-[8/5] overflow-hidden rounded-xl border bg-card text-left shadow-sm group-hover:border-primary/50">
    <div class="w-[160%] origin-top-left scale-[0.625] space-y-4 p-6">
      <template v-if="path === '/admin/ops/users'">
        <div class="flex gap-3"><EInput placeholder="按姓名查询" /><EButton>查询</EButton></div>
        <ETable :columns="[{ key: 'id', title: 'ID' }, { key: 'name', title: '姓名' }, { key: 'role', title: '角色' }]"
          :data="[{ id: 1, name: '林晨', role: '管理员' }, { id: 2, name: '周宁', role: '运营' }, { id: 3, name: '沈青', role: '运营' }]" />
      </template>
      <template v-else-if="path === '/admin/quota'">
        <ETypography variant="large">请求趋势</ETypography>
        <ELineChart label="请求趋势" :categories="['一', '二', '三', '四', '五', '六', '日']"
          :series="[{ key: 'requests', label: '请求', values: [30, 40, 32, 55, 48, 60, 81] }]" />
      </template>
      <template v-else>
        <div class="flex items-center gap-3"><EAvatar fallback="林" /><ETypography variant="large">林晨</ETypography></div>
        <ECard title="账号与偏好">
          <div class="flex items-center justify-between"><ELabel>显示名称</ELabel><EButton variant="outline" size="sm">修改</EButton></div>
          <ESeparator class="my-4" />
          <div class="flex justify-between"><ELabel>接收通知</ELabel><ESwitch :model-value="true" /></div>
        </ECard>
      </template>
    </div>
  </div>
</template>
