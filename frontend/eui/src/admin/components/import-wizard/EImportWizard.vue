<script setup lang="ts">
import type { EImportWizardProps } from './types'
import { EButton, EStepper } from '../../../index'
defineProps<EImportWizardProps>()
defineEmits<{ 'update:step': [step: 1 | 2 | 3], submit: [], cancel: [] }>()
const steps = ['选择文件', '字段映射', '数据校验', '导入结果'].map(title => ({ title }))
</script>
<template>
  <section class="space-y-5" :aria-busy="busy">
    <p class="sr-only" role="status">第 {{ step }} 步，{{ steps[step - 1].title }}</p>
    <EStepper inert :items="steps" :model-value="step" />
    <slot :step="step" />
    <footer class="flex flex-wrap items-center gap-2">
      <div class="mr-auto text-sm" role="status"><slot name="summary" /></div>
      <EButton type="button" variant="outline" :disabled="busy" @click="$emit('cancel')">{{ step === 4 ? '完成' : '取消导入' }}</EButton>
      <EButton type="button" v-if="step === 2 || step === 3" variant="outline" :disabled="busy" @click="$emit('update:step', step === 3 ? 2 : 1)">上一步</EButton>
      <EButton type="button" v-if="step < 3" :disabled="busy || !ready" @click="$emit('update:step', step === 1 ? 2 : 3)">下一步</EButton>
      <EButton type="button" v-if="step === 3" data-submit :disabled="busy || !ready" @click="$emit('submit')">导入有效记录</EButton>
    </footer>
  </section>
</template>
