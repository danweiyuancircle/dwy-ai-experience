<script setup lang="ts">
import { reactive, ref } from 'vue'
import { EButton, EForm, EFormItem, EInput, ELabel, ESeparator, ESwitch, useMessage, type EFormExpose } from '../src/core'
import { ERecordActions } from '../src/admin/components'

const form = ref<EFormExpose>()
const saved = { name: '研发团队', weekly: true, alerts: false }
const draft = reactive({ ...saved })
const message = useMessage()
function save() {
  Object.assign(saved, draft)
  message.success('已保存到当前示例，离开页面后重置')
}
function cancel() {
  Object.assign(draft, saved)
  form.value?.clearValidate()
}
</script>

<template>
  <EForm ref="form" class="mx-auto w-full max-w-2xl" :model="draft"
    :rules="{ name: { required: true, pattern: /\S/, message: '请输入团队名称' } }" @submit="save">
    <ELabel as="h2" class="text-base font-semibold">基本信息</ELabel>
    <EFormItem label="团队名称" prop="name" required>
      <EInput v-model="draft.name" :maxlength="60" />
    </EFormItem>
    <ESeparator />
    <ELabel as="h2" class="text-base font-semibold">通知偏好</ELabel>
    <ESwitch v-model="draft.weekly" label="接收团队周报" />
    <ESwitch v-model="draft.alerts" label="接收任务失败通知" />
    <ESeparator />
    <ERecordActions>
      <EButton type="submit">保存设置</EButton>
      <EButton type="button" variant="outline" @click="cancel">取消</EButton>
    </ERecordActions>
  </EForm>
</template>
