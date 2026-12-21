<script lang="ts">
import { computed, ref, useId } from 'vue'
import { z } from 'zod'
import { storage } from '@dwydev/eui/kit'

const key = 'playground:admin:preferences'
const schema = z.object({ name: z.string().trim().min(1).max(32), notifications: z.boolean() })
const saved = ref({ name: '林晨', notifications: true })
const message = ref('')
try {
  const value = storage.get(key)
  if (value !== undefined) {
    const parsed = schema.safeParse(value)
    if (parsed.success) saved.value = parsed.data
    else message.value = '本地设置格式异常，请重新填写。'
  }
} catch (error) {
  if (!(error instanceof DOMException)) throw error
  message.value = '浏览器不允许读取本地设置。'
}
/** 仅供 Playground 顶栏和设置页共享当前本地演示用户。 */
export const displayName = computed(() => saved.value.name)
</script>

<script setup lang="ts">
import { EAccountSummary, ESettingsRow } from '@dwydev/eui/admin/components'
import { useMessage } from '@dwydev/eui'

const formId = useId()
const editing = ref(false)
const draft = ref({ name: '' })
const toast = useMessage()
const dialogError = ref('')

function editName() {
  draft.value.name = saved.value.name
  dialogError.value = ''
  editing.value = true
}

function save(patch: Partial<typeof saved.value>) {
  const result = schema.safeParse({ ...saved.value, ...patch })
  if (!result.success) {
    dialogError.value = '显示名称需要 1 至 32 个字符。'
    return
  }
  try {
    storage.set(key, result.data)
    saved.value = result.data
    editing.value = false
    message.value = ''
    toast.success('已保存到当前浏览器')
  } catch (error) {
    if (!(error instanceof DOMException)) throw error
    const reason = '无法保存，请检查浏览器存储权限与可用空间。'
    if (editing.value) dialogError.value = reason
    else message.value = reason
  }
}
</script>

<template>
  <div class="mx-auto flex w-full max-w-[50rem] flex-col gap-4">
    <EAccountSummary :name="saved.name" description="admin@example.com" role="管理员" />
    <ECard title="账号与偏好" class="gap-4 py-5 shadow-none">
      <ESettingsRow label="显示名称" :description="saved.name">
        <EButton size="sm" variant="outline" @click="editName">修改</EButton>
      </ESettingsRow>
      <ESeparator />
      <ESettingsRow label="接收通知" description="本地演示，不会发送通知。">
        <ELabel>
          <span class="sr-only">接收通知</span>
          <ESwitch :model-value="saved.notifications" @update:model-value="save({ notifications: $event })" />
        </ELabel>
      </ESettingsRow>
      <EAlert v-if="message" variant="destructive" class="mt-4" :title="message" />
    </ECard>
    <EFormDialog v-model:open="editing" title="修改显示名称" size="420px" :form="formId" confirm-text="保存">
      <EForm :id="formId" :model="draft" label-position="top" @submit="save(draft)">
        <EFormItem label="显示名称" prop="name" required>
          <EInput v-model="draft.name" :maxlength="32" @update:model-value="dialogError = ''" />
        </EFormItem>
        <EAlert v-if="dialogError" variant="destructive" :title="dialogError" />
      </EForm>
    </EFormDialog>
  </div>
</template>
