<script setup lang="ts">
import { ERequestFeedback } from '../../../admin/components'
import { onMounted, ref } from 'vue'
import { PASSWORD_MAX_LENGTH, type PasswordPolicy } from '../password'

const props = defineProps<{
  /** 返回当前应用公开能力的 data，不传入完整响应或私有配置。 */
  loadCapabilities: () => Promise<unknown>
}>()

defineSlots<{
  /** 仅在邮箱认证可用且策略通过校验后挂载表单。 */
  default(props: { passwordPolicy: PasswordPolicy; cooldownSeconds: number }): unknown
}>()

const policy = ref<PasswordPolicy>()
const cooldown = ref<number>()
const loading = ref(true)

function integerInRange(value: unknown, min: number, max: number): value is number {
  return typeof value === 'number' && Number.isInteger(value) && value >= min && value <= max
}

async function load() {
  loading.value = true
  try {
    const data = await props.loadCapabilities()
    if (!data || typeof data !== 'object' || !('password_policy' in data) || !('email_resend_after' in data)) return
    const rules = data.password_policy
    if (!rules || typeof rules !== 'object' || !('min_length' in rules) || !('min_classes' in rules)) return
    if (!integerInRange(rules.min_length, 1, PASSWORD_MAX_LENGTH) || !integerInRange(rules.min_classes, 0, 4)) return
    if (!integerInRange(data.email_resend_after, 1, Number.MAX_SAFE_INTEGER)) return
    policy.value = { min_length: rules.min_length, min_classes: rules.min_classes }
    cooldown.value = data.email_resend_after
  } catch {
    // 请求错误可能含响应原文。仅显示可重试的提示，避免向表单下发猜测的规则。
    policy.value = undefined
  } finally {
    loading.value = false
  }
}

onMounted(load)
</script>

<template>
  <slot v-if="policy && cooldown !== undefined" :password-policy="policy" :cooldown-seconds="cooldown" />
  <ERequestFeedback v-else :loading="loading" error="账号安全设置加载失败" @retry="load" />
</template>
