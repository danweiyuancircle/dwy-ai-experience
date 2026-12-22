<script setup lang="ts">
import { useBlueLocale } from '../../core/locale'
import { onMounted, shallowRef, ref } from 'vue'
import { EButton } from '../../core/index'
import { PASSWORD_MAX_LENGTH, type PasswordPolicy } from '../account/password'

const { t } = useBlueLocale()

/** 仅向插槽提供经验证的服务端策略。 */
const props = defineProps<{ loadCapabilities: () => Promise<unknown> }>()
type Policy = { passwordPolicy: PasswordPolicy; cooldownSeconds: number }
defineSlots<{default(policy: Policy): unknown}>()
const policy = shallowRef<Policy>()
const busy = ref(true)
async function load() {
  busy.value = true
  try {
    const data = await props.loadCapabilities() as { password_policy?: PasswordPolicy; email_resend_after?: number } | null
    const rules = data?.password_policy
    const delay = data?.email_resend_after
    if (!rules || !Number.isInteger(rules.min_length) || rules.min_length < 1 || rules.min_length > PASSWORD_MAX_LENGTH ||
      !Number.isInteger(rules.min_classes) || rules.min_classes < 0 || rules.min_classes > 4 ||
      !delay || !Number.isSafeInteger(delay) || delay < 1) return
    policy.value = {passwordPolicy: {min_length: rules.min_length, min_classes: rules.min_classes}, cooldownSeconds: delay}
  } catch {
    policy.value = undefined
  } finally {
    busy.value = false
  }
}
onMounted(load)
</script>
<template>
  <slot v-if="policy" v-bind="policy" />
  <div v-else class="flex items-center justify-center gap-3 p-8 text-sm" role="status">
    {{ busy ? t('正在加载账号安全设置…', 'Loading account security settings…') : t('账号安全设置加载失败', 'Could not load account security settings') }}
    <EButton v-if="!busy" variant="outline" data-testid="retry" @click="load">{{ t('重试', 'Retry') }}</EButton>
  </div>
</template>
