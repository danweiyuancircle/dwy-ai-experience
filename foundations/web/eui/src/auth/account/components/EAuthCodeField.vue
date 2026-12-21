<!--
  EAuthCodeField 邮箱验证码输入行
  输入框 + 定宽「获取验证码」按钮，注册/重置密码共用，避免倒计时导致按钮宽度跳动。
-->
<script setup lang="ts">
import { EButton } from '../../../components/button'
import { EInput } from '../../../components/input'

defineProps<{
  /** 验证码 v-model */
  modelValue: string
  /** 倒计时剩余秒数，>0 时按钮禁用并显示 Ns */
  countdown: number
  /** 发送中 loading */
  loading?: boolean
  /**
   * PoW / 发码请求中的按钮文案。冷却秒数优先于本字段。
   * 缺省仍显示「获取验证码」。
   */
  loadingText?: string
  /** 输入框 maxlength */
  maxlength?: number
  /** 输入框 placeholder */
  placeholder?: string
}>()

defineEmits<{
  'update:modelValue': [value: string]
  send: []
}>()
</script>

<template>
  <div class="flex min-w-0 flex-col gap-2 sm:flex-row sm:items-center">
    <EInput
      :model-value="modelValue"
      class="min-w-0 w-full flex-1"
      :placeholder="placeholder ?? '请输入验证码'"
      :maxlength="maxlength ?? 8"
      autocomplete="one-time-code"
      @update:model-value="$emit('update:modelValue', $event)"
    />
    <EButton
      type="button"
      variant="outline"
      class="w-full shrink-0 whitespace-nowrap sm:w-[8.5rem]"
      :loading="loading"
      :disabled="countdown > 0 || loading"
      @click="$emit('send')"
    >
      {{ countdown > 0 ? `${countdown}s` : (loading && loadingText ? loadingText : '获取验证码') }}
    </EButton>
  </div>
</template>
