<script setup lang="ts">
import { computed, ref } from 'vue'
import { ESwitch, ETypography } from '../../src'
import { EAccountSummary, EActivityLog, ESettingsRow, EWorkspaceSwitcher, type ActivityEntry } from '../../src/admin/components'

const spaces = ref([
  { label: '产品团队', value: 'product', role: '管理员', weekly: true },
  { label: '设计团队', value: 'design', role: '成员', weekly: false },
])
const selected = ref('product')
const current = computed(() => spaces.value.find(item => item.value === selected.value)!)
const actor = '林晓'
const log = ref<ActivityEntry[]>([])

function subscribe(enabled: boolean) {
  const space = current.value
  log.value.unshift({
    id: log.value.length, actor, time: new Date().toLocaleTimeString(),
    action: space.label + '周报', before: space.weekly ? '订阅' : '关闭', after: enabled ? '订阅' : '关闭',
  })
  space.weekly = enabled
}
</script>

<template>
  <div class="grid min-w-0 gap-4">
    <EWorkspaceSwitcher v-model="selected" :options="spaces" class="max-w-60" />
    <EAccountSummary :name="actor" description="lin@example.org" :role="current.role" />
    <ESettingsRow label="每周摘要" :description="'每周一接收' + current.label + '动态'">
      <ESwitch aria-label="每周摘要" :model-value="current.weekly" @update:model-value="subscribe" />
    </ESettingsRow>
    <ETypography variant="large" as="h3">本次操作</ETypography>
    <EActivityLog v-if="log.length" :items="log" />
    <ETypography v-else variant="muted">切换订阅开关后，可在这里查看所有团队的变更。</ETypography>
  </div>
</template>
