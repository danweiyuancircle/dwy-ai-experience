<script setup lang="ts">
import { reactive, ref } from 'vue'
import { ChevronDown, Plus } from 'lucide-vue-next'
import {
  EAccordion, EAlert, EAutocomplete, EAvatar, EBadge, EButton, ECard, ECardContent, ELabel, ECheckbox, EDataTable,
  EDatePicker, EDialog, EDropdown, EEmpty, EExpandableText, EForm, EFormDialog, EFormItem,
  EInput, ENumberField, EPagination, EPanel, EPopover, EProgress, ESelect, ESeparator,
  ESegmented, ESheet, ESkeleton, ESpinner, ESwitch, ETable, ETabs, ETextarea, ETimePicker, ETooltip,
  useMessage, useMessageBox, type EFormExpose,
} from '../src/core'

/** 由 Playground 导航指定当前展示的技术组件组。 */
defineProps<{ section: 'basic' | 'forms' | 'feedback' | 'data' }>()

const toast = useMessage()
const box = useMessageBox()
const tab = ref('members')
const role = ref('all')
const roleOptions = [{ label: '全部', value: 'all' }, { label: '管理员', value: '管理员' }, { label: '成员', value: '成员' }]
const form = ref<EFormExpose>()
const task = reactive({
  name: '', owner: '', period: 'week', limit: 10, date: '', time: '09:00',
  notes: '', enabled: true, notify: false,
})
const periods = [{ label: '每天', value: 'day' }, { label: '每周', value: 'week' }]
const members = ['林可', '陈欣', '张宁', '林远', '沈安', '陈航'].map((name, id) => ({
  id, name, role: id === 0 ? '管理员' : '成员',
}))
async function suggest(query: string) {
  return members.filter(m => m.name.includes(query)).map(m => ({ label: m.name, value: m.id }))
}

const dialog = ref(false)
const sheet = ref(false)
const editing = ref(false)
const title = ref('研发周报')
const draft = ref('')
async function resetTitle() {
  if (await box.confirm('恢复默认名称？', '重置任务') === 'confirm') title.value = '研发周报'
}
const progress = ref(50)
const page = ref(1)
const selected = ref<(string | number)[]>([])
const columns = [{ key: 'name', title: '姓名' }, { key: 'role', title: '角色' }]
</script>

<template>
  <div class="grid min-w-0 gap-4">
    <template v-if="section === 'basic'">
      <EPanel title="按钮与菜单" description="EButton · ETooltip · EDropdown · EPopover">
        <div class="flex flex-wrap items-center gap-3">
          <ETooltip content="打开任务编辑器">
            <EButton @click="dialog = true"><Plus />新建任务</EButton>
          </ETooltip>
          <EPopover>
            <template #trigger><EButton variant="outline">成员详情</EButton></template>
            <ECard class="border-0 py-0 shadow-none"><ECardContent class="flex items-center gap-3 px-0"><EAvatar fallback="林" />林可<EBadge>管理员</EBadge></ECardContent></ECard>
          </EPopover>
          <EDropdown :items="periods.map(p => ({ key: p.label, label: p.label }))" @select="toast.info($event)">
            <EButton variant="secondary">选择频率<ChevronDown /></EButton>
          </EDropdown>
          <EButton loading>保存中</EButton>
          <EButton disabled variant="outline">已禁用</EButton>
        </div>
        <EDialog v-model:open="dialog" title="新建任务">
          <ELabel for="new-task">任务名称</ELabel><EInput id="new-task" v-model="task.name" />
          <template #footer><EButton variant="outline" @click="dialog = false">关闭</EButton></template>
        </EDialog>
      </EPanel>
      <EPanel title="标签页与分段单选" description="ETabs 切换成员与权限面板，ESegmented 只筛选成员角色。">
        <ETabs v-model="tab" :items="[{ key: 'members', label: '团队成员' }, { key: 'roles', label: '角色权限' }]">
          <template #tab-members>
            <div class="flex flex-wrap items-center gap-2 py-2">
              <ESegmented v-model="role" label="角色" :options="roleOptions" />
            </div>
            <template v-for="(member, index) in members.slice(0, 3).filter(m => role === 'all' || m.role === role)" :key="member.id">
              <ESeparator v-if="index" />
              <div class="flex items-center gap-3 py-3 text-sm">
                <EAvatar :fallback="member.name[0]" />{{ member.name }}
                <EBadge :variant="member.id ? 'secondary' : 'default'">{{ member.role }}</EBadge>
              </div>
            </template>
          </template>
          <template #tab-roles>
            <EAccordion collapsible :items="[{ key: 'admin', title: '管理员' }, { key: 'member', title: '成员' }]">
              <template #admin>可以邀请成员、分配角色和修改团队设置。</template>
              <template #member>可以查看团队资料和编辑自己的任务。</template>
            </EAccordion>
          </template>
        </ETabs>
      </EPanel>
    </template>

    <EPanel v-else-if="section === 'forms'" title="定时任务" description="EForm · EFormItem · EInput · EAutocomplete · ESelect · ENumberField · EDatePicker · ETimePicker · ETextarea · ESwitch · ECheckbox">
      <EForm ref="form" :model="task" :rules="{ name: { required: true, message: '请输入任务名称' } }"
        @submit="toast.success('表单校验通过')">
        <div class="grid gap-4 sm:grid-cols-2">
          <EFormItem prop="name" label="任务名称" required><EInput v-model="task.name" placeholder="研发周报" /></EFormItem>
          <EFormItem prop="owner" label="负责人"><EAutocomplete v-model="task.owner" :fetch-suggestions="suggest" placeholder="输入林或陈" /></EFormItem>
          <EFormItem prop="period" label="执行频率"><ESelect v-model="task.period" class="w-full" :options="periods" /></EFormItem>
          <EFormItem prop="limit" label="保留份数"><ENumberField v-model="task.limit" :min="1" :max="100" /></EFormItem>
          <EFormItem prop="date" label="开始日期"><EDatePicker v-model="task.date" clearable /></EFormItem>
          <EFormItem prop="time" label="执行时间"><ETimePicker v-model="task.time" /></EFormItem>
        </div>
        <EFormItem prop="notes" label="备注"><ETextarea v-model="task.notes" placeholder="填写任务说明" /></EFormItem>
        <div class="flex flex-wrap gap-6">
          <ESwitch v-model="task.enabled" label="启用任务" />
          <ECheckbox v-model="task.notify" label="完成后通知我" />
        </div>
        <ESeparator />
        <div class="flex gap-2">
          <EButton type="submit">校验表单</EButton>
          <EButton type="button" variant="outline" @click="form?.resetFields()">重置</EButton>
        </div>
      </EForm>
    </EPanel>

    <template v-else-if="section === 'feedback'">
      <EPanel title="提示与弹层" description="EAlert · useMessage · EConfirmDialog · EDialog · EFormDialog · ESheet">
        <EAlert title="当前任务" :description="title" />
        <div class="mt-4 flex flex-wrap gap-2">
          <EButton @click="draft = title; editing = true">重命名</EButton>
          <EButton variant="outline" @click="toast.info(title)">消息提示</EButton>
          <EButton variant="outline" @click="sheet = true">打开抽屉</EButton>
          <EButton variant="outline" @click="resetTitle">重置名称</EButton>
        </div>
        <EFormDialog v-model:open="editing" title="重命名任务" :confirm-disabled="!draft.trim()"
          @confirm="title = draft.trim(); editing = false">
          <EFormItem label="任务名称"><EInput v-model="draft" /></EFormItem>
        </EFormDialog>
        <ESheet v-model:open="sheet" title="任务详情" aria-describedby="task-description"><p id="task-description" class="px-4 text-sm">{{ title }}</p></ESheet>
      </EPanel>
      <EPanel title="加载与进度" description="EProgress · ESpinner · ESkeleton">
        <div class="flex items-center gap-3">
          <EProgress :model-value="progress" aria-label="任务进度" />
          <EButton variant="outline" @click="progress = progress === 100 ? 0 : progress + 25">
            {{ progress === 100 ? '重新开始' : '增加 25%' }}
          </EButton>
        </div>
        <div v-if="progress < 100" class="mt-4 flex items-center gap-3">
          <ESpinner /><ESkeleton class="h-4 w-40" />
        </div>
      </EPanel>
    </template>

    <template v-else>
      <EPanel title="本地搜索与分页" description="EDataTable">
        <EDataTable :columns="columns.map(c => ({ key: c.key, label: c.title }))" :rows="members" searchable :page-size="3">
          <template #role="{ value }"><EBadge variant="secondary">{{ value }}</EBadge></template>
        </EDataTable>
      </EPanel>
      <EPanel title="跨页选择" description="ETable · EPagination">
        <template #action><EBadge variant="outline">已选 {{ selected.length }} 人</EBadge></template>
        <ETable v-model:selected-keys="selected" :columns="columns" :data="members.slice((page - 1) * 3, page * 3)" selectable />
        <EPagination v-model="page" :total="members.length" :page-size="3" />
      </EPanel>
      <EPanel title="长文本与空状态" description="EExpandableText · EEmpty">
        <div class="max-w-sm text-sm">
          <EExpandableText text="本周团队更新了任务执行计划。管理员可以调整任务的执行频率、开始日期和保留份数，团队成员可以在任务详情中查看执行情况，也可以订阅任务完成通知。" />
        </div>
        <EEmpty title="暂无执行记录" description="任务首次完成后，这里会显示执行时间和结果。" />
      </EPanel>
    </template>
  </div>
</template>
