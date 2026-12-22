<script setup lang="ts">
import { computed, onMounted, reactive, ref, useId } from 'vue'
import {
  EAutocomplete, EButton, ECheckbox, EDatePicker, EForm, EFormDialog, EFormItem, EInput,
  ELabel, ENumberField, ESelect, ESwitch, ETextarea, ETimePicker, type EFormExpose,
} from '../../src/core'

/** 预览实例由组件名和形态共同标识，初值按 formShapes 中的形态设定。 */
const props = defineProps<{ name: string; shape: string; disabled: boolean; size: 'sm' | 'default' | 'lg' }>()
const fieldId = useId()
const locked = computed(() => props.disabled || ['禁用', '禁用且选中', '禁用且开启'].includes(props.shape))
const email = ref(props.shape === '校验错误' ? 'name@' : ['只读', '禁用'].includes(props.shape) ? 'name@example.com' : '')
const notes = ref(props.shape === '多行输入' ? '' : '每周五汇总团队进展。')
const team = ref(props.shape === '占位提示' ? undefined : 'design')
const teams = [
  { label: '设计组', value: 'design' },
  { label: '研发组', value: 'development' },
  { label: '运营组', value: 'operations', disabled: props.shape === '禁用选项' },
]
const checked = ref(['已选中', '禁用且选中'].includes(props.shape))
const enabled = ref(['开启', '禁用且开启', '关联开关'].includes(props.shape))
const member = ref(props.shape === '已选择' ? '林可' : '')
const count = ref(props.shape === '小数精度' ? 1.25 : props.shape === '固定步长' ? 10 : 3)
const date = ref(props.shape === '选择日期' ? '' : '2026-12-15')
const time = ref(props.shape === '选择时间' ? '' : props.shape === '秒级精度' ? '09:30:15' : '09:30')
const form = reactive({ project: props.shape === '重置表单' ? '研发周报' : '' })
const formRef = ref<EFormExpose>()
const submitted = ref('')
const open = ref(false)
const title = ref('产品周报')
const draft = ref('')
const linked = props.shape === '关联表单'

onMounted(() => {
  if (props.shape === '校验错误') void formRef.value?.validate()
})

async function suggest(query: string) {
  return ['林可', '林远', '陈欣', '陈航'].filter(label => label.includes(query)).map(label => ({ label, value: label }))
}

function rename() {
  title.value = draft.value.trim()
  open.value = false
}
</script>

<template>
  <div class="grid w-full max-w-sm gap-3">
    <template v-if="name === 'EInput'">
      <EInput v-if="shape === '密码'" type="password" autocomplete="new-password" aria-label="密码" placeholder="请输入密码" :disabled="locked" />
      <EInput v-else-if="shape === '搜索'" type="search" aria-label="搜索项目" placeholder="搜索项目" :disabled="locked" />
      <EForm v-else-if="shape === '校验错误'" ref="formRef" :model="{ email }"
        :rules="{ email: { type: 'email', required: true, message: '请输入有效的邮箱地址' } }">
        <EFormItem label="邮箱" prop="email">
          <EInput v-model="email" :disabled="locked" @blur="formRef?.validate()" />
        </EFormItem>
      </EForm>
      <EInput v-else v-model="email" type="email" aria-label="邮箱" placeholder="name@example.com" :readonly="shape === '只读'" :disabled="locked" />
    </template>
    <template v-else-if="name === 'ELabel'">
      <template v-if="shape === '关联输入框'">
        <ELabel :for="fieldId">邮箱地址</ELabel>
        <EInput :id="fieldId" v-model="email" type="email" placeholder="name@example.com" :disabled="locked" />
      </template>
      <div v-else class="flex items-center gap-2">
        <ECheckbox v-if="shape === '关联复选框'" :id="fieldId" v-model="checked" :disabled="locked" />
        <ESwitch v-else :id="fieldId" v-model="enabled" :disabled="locked" />
        <ELabel :for="fieldId">接收邮件通知</ELabel>
      </div>
    </template>
    <template v-else-if="name === 'ETextarea'">
      <ETextarea v-model="notes" aria-label="项目说明" placeholder="填写项目说明" :rows="4" :disabled="locked"
        :readonly="shape === '只读'" :maxlength="shape === '字数限制' ? 50 : undefined" />
      <span v-if="shape === '字数限制'" class="text-right text-sm text-muted-foreground">{{ notes.length }} / 50</span>
    </template>
    <ESelect v-else-if="name === 'ESelect'" v-model="team" aria-label="团队" placeholder="请选择团队" class="w-full" :options="teams"
      :size="size === 'sm' || shape === '小尺寸' ? 'sm' : 'default'" :disabled="locked" />
    <ECheckbox v-else-if="name === 'ECheckbox'" v-model="checked" label="同时发送邮件" :disabled="locked" />
    <ESwitch v-else-if="name === 'ESwitch'" v-model="enabled" label="接收消息通知" :disabled="locked" />
    <EAutocomplete v-else-if="name === 'EAutocomplete'" v-model="member" aria-label="成员" placeholder="输入林或陈查找成员"
      :fetch-suggestions="suggest" :debounce="shape === '延迟查询' ? 500 : 0" :disabled="locked" />
    <template v-else-if="name === 'ENumberField'">
      <ENumberField v-if="shape === '小数精度'" v-model="count" aria-label="单价" :precision="2" :step="0.01" :disabled="locked" />
      <ENumberField v-else-if="shape === '固定步长'" v-model="count" aria-label="每页条数" :min="5" :step="5" :disabled="locked" />
      <ENumberField v-else v-model="count" aria-label="份数" :min="1" :max="10" :disabled="locked" />
      <span class="text-sm text-muted-foreground">当前值 {{ count ?? '未填写' }}</span>
    </template>
    <template v-else-if="name === 'EDatePicker'">
      <EDatePicker v-if="shape === '日期范围限制'" v-model="date" min="2026-12-01" max="2026-12-31" :disabled="locked" />
      <EDatePicker v-else v-model="date" clearable :disabled="locked" />
    </template>
    <ETimePicker v-else-if="name === 'ETimePicker'" v-model="time" :clearable="shape === '可清空'"
      :step="shape === '秒级精度' ? 1 : 60" :disabled="locked" />
    <EForm v-else-if="name === 'EForm'" ref="formRef" :model="form" :disabled="locked"
      :rules="{ project: { required: true, message: '请输入项目名称' } }" @submit="submitted = form.project">
      <EFormItem label="项目名称" prop="project" required>
        <EInput v-model="form.project" placeholder="填写项目名称" @update:model-value="submitted = ''" />
      </EFormItem>
      <EButton type="submit" :size="size">校验表单</EButton>
      <EButton v-if="shape === '重置表单'" type="button" variant="outline" :size="size"
        @click="formRef?.resetFields(); submitted = ''">重置</EButton>
      <p v-if="submitted" role="status" class="text-sm text-muted-foreground">{{ submitted }} 校验通过</p>
    </EForm>
    <template v-else-if="name === 'EFormItem'">
      <EForm v-if="shape === '校验错误'" ref="formRef" :model="{ member }"
        :rules="{ member: { required: true, message: '请输入联系人姓名' } }">
        <EFormItem label="联系人" prop="member" required>
          <EInput v-model="member" placeholder="填写联系人姓名" :disabled="locked" @blur="formRef?.validate()" />
        </EFormItem>
      </EForm>
      <EFormItem v-else label="联系人" :required="shape !== '选填'">
        <EInput v-model="member" :required="shape !== '选填'" placeholder="填写联系人姓名" :disabled="locked" />
      </EFormItem>
    </template>
    <template v-else-if="name === 'EFormDialog'">
      <div class="flex flex-wrap items-center justify-between gap-3">
        <span class="break-all text-sm">{{ title }}</span>
        <EButton :disabled="locked" :size="size" @click="draft = linked ? '' : title; open = true">重命名</EButton>
      </div>
      <EFormDialog v-model:open="open" title="重命名报告" :form="linked ? fieldId : undefined"
        :description="shape === '禁用确认' ? '报告已归档，无法修改名称。' : undefined"
        :confirm-disabled="shape === '禁用确认' || (!linked && !draft.trim())" @confirm="rename">
        <EForm v-if="linked" :id="fieldId" :model="{ draft }" :rules="{ draft: { pattern: /\S/, required: true, message: '请输入报告名称' } }" @submit="rename">
          <EFormItem label="报告名称" prop="draft" required><EInput v-model="draft" /></EFormItem>
        </EForm>
        <EFormItem v-else label="报告名称" required><EInput v-model="draft" :readonly="shape === '禁用确认'" /></EFormItem>
      </EFormDialog>
    </template>
  </div>
</template>
