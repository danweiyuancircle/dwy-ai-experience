<script setup lang="ts">
import { useBlueLocale } from '../../core/locale'
import { EFormItem } from '../../core/index'
import { CURRENT_PASSWORD_MAX_LENGTH, PASSWORD_MAX_LENGTH, type PasswordPolicy } from '../account/password'
import ESecretInput from './ESecretInput.vue'

const { t } = useBlueLocale()

/** 宿主 EForm 使用同一 passwordProp 与 createPasswordRules，初设无需当前密码。 */
withDefaults(defineProps<{ policy:PasswordPolicy; passwordProp?:string; passwordLabel?:string; requireCurrentPassword?:boolean }>(), {
  passwordProp:'password',
})
const current = defineModel<string>('currentPassword', {default:''})
const password = defineModel<string>('password', { required:true })
const confirm = defineModel<string>('confirmPassword', { required:true })
</script>
<template>
  <EFormItem v-if="requireCurrentPassword" :label="t('当前密码', 'Current password')" prop="currentPassword" required>
    <ESecretInput v-model="current" name="current-password" autocomplete="current-password" :aria-label="t('当前密码', 'Current password')" :placeholder="t('请输入当前密码', 'Enter your current password')" :maxlength="CURRENT_PASSWORD_MAX_LENGTH" />
  </EFormItem>
  <EFormItem :label="passwordLabel ?? t('新密码', 'New password')" :prop="passwordProp" required>
    <ESecretInput v-model="password" name="new-password" autocomplete="new-password" :aria-label="passwordLabel ?? t('新密码', 'New password')" :maxlength="PASSWORD_MAX_LENGTH"
      :placeholder="t('至少 ' + policy.min_length + ' 位', 'At least ' + policy.min_length + ' characters') +
        (policy.min_classes ? t('，须含至少 ' + policy.min_classes + ' 类字符', ', at least ' + policy.min_classes + ' character types') : '')" />
  </EFormItem>
  <EFormItem :label="t('确认密码', 'Confirm password')" prop="confirmPassword" required>
    <ESecretInput v-model="confirm" name="confirm-password" autocomplete="new-password" :aria-label="t('确认密码', 'Confirm password')" :placeholder="t('再次输入密码', 'Re-enter your password')" :maxlength="PASSWORD_MAX_LENGTH" />
  </EFormItem>
</template>
