<script setup lang="ts">
import { useBlueLocale } from '../../core/locale'
import { ref, onBeforeUnmount, type Component } from 'vue'
import { EButton, EInput, useMessage } from '../../core/index'
import { isEmail, isApiBusinessError, useCountdown } from '../../kit'
import { ALTCHA_FAILED_MESSAGE } from '../account/model/constants'

const { t } = useBlueLocale()

const props = defineProps<{
  widget:Component; email:string; cooldown:number; lock?:number
  send:(email:string, proof:string)=>Promise<unknown>
}>()
const code = defineModel<string>({required:true})
const challenge = ref<{verify:()=>Promise<string|null>;reset:()=>void}>()
const payload = ref('')
const sending = ref(false)
const {remaining,start} = useCountdown(0)
const message = useMessage()
let active = true
onBeforeUnmount(() => {active = false})
async function request() {
  if (sending.value || (props.lock ?? remaining.value) > 0) return
  const email = props.email
  if (email.length > 254 || !isEmail(email)) return message.error(t('请输入有效的邮箱地址', 'Enter a valid email address'))
  sending.value = true
  try {
    const proof = await challenge.value?.verify()
    if (!active || email !== props.email || proof === null) return
    if (!proof) return message.error(t(ALTCHA_FAILED_MESSAGE, 'Verification failed. Try again.'))
    await props.send(email, proof)
    if (active) {
      if (props.lock === undefined) start(props.cooldown)
      message.success(t('验证码已发送到邮箱，请查收', 'Check your email for the verification code'))
    }
  } catch (error) {
    message.error(isApiBusinessError(error) ? error.message : t('验证码发送失败，请稍后重试', 'Could not send the verification code. Try again later.'))
  } finally {
    challenge.value?.reset()
    sending.value = false
  }
}
</script>
<template>
  <div class="flex w-full min-w-0 flex-col gap-2 sm:flex-row">
    <component :is="widget" ref="challenge" v-model="payload" />
    <EInput v-model="code" name="code" maxlength="8" :aria-label="t('邮箱验证码', 'Email verification code')" autocomplete="one-time-code" :placeholder="t('请输入验证码', 'Enter the verification code')" required />
    <EButton type="button" variant="outline" :disabled="(lock ?? remaining) > 0" :loading="sending" @click="request">{{ sending ? t('正在验证…', 'Verifying…') : (lock ?? remaining) ? (lock ?? remaining) + 's' : t('获取验证码', 'Send code') }}</EButton>
  </div>
</template>
