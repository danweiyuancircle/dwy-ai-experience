<script setup lang="ts">
import { computed, ref } from 'vue'
import { EButton, EStepper, ETypography } from '../../src'

const items = [
  { title: '选文件', heading: '检查成员名单', text: '打开示例文件，确认每行对应一位成员。', tip: '示例名单包含姓名、昵称和团队。' },
  { title: '映射', heading: '选择显示名来源', text: '用姓名或昵称作为成员列表的显示名。', tip: '昵称不完整时，可以改用姓名。' },
  { title: '校验', heading: '核对有效记录', text: '检查每一行的校验结果，再导入有效记录。', tip: '缺少显示名的成员会被跳过。' },
]
const step = ref(1)
const current = computed(() => items[step.value - 1])
</script>

<template>
  <div class="grid min-w-0 gap-6">
    <EStepper v-model="step" :items="items" />
    <div class="space-y-2" aria-live="polite">
      <ETypography variant="h4" as="h3">{{ current.heading }}</ETypography>
      <ETypography class="mt-0">{{ current.text }}</ETypography>
      <ETypography variant="muted">{{ current.tip }}</ETypography>
    </div>
    <div class="flex flex-wrap gap-2">
      <EButton variant="outline" :disabled="step === 1" @click="step--">上一步</EButton>
      <EButton v-if="step < items.length" @click="step++">下一步</EButton>
      <EButton v-else @click="step = 1">重新阅读</EButton>
    </div>
  </div>
</template>
