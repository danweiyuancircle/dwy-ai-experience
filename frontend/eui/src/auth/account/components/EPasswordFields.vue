<!-- 密码业务字段组：EUI 负责表单上下文、错误关联与明文隐藏，宿主负责提交流程。 -->
<script setup lang="ts">
import { EFormItem, EInput } from '../../../index'
import { CURRENT_PASSWORD_MAX_LENGTH, PASSWORD_MAX_LENGTH, type PasswordPolicy } from '../password'

/** 字段映射兼容既有表单；不包含登录字段，避免给旧密码加新复杂度。 */
withDefaults(defineProps<{
  /** 后端公开的当前应用策略。 */
  policy: PasswordPolicy
  /** 新密码在宿主 EForm 中的 key。 */
  passwordProp?: string
  /** 注册使用“密码”，其余入口使用“新密码”。 */
  passwordLabel?: string
  /** 已有密码账户才展示当前密码。 */
  requireCurrentPassword?: boolean
}>(), { passwordProp: 'password', passwordLabel: '新密码', requireCurrentPassword: false })

/** 明文只通过 EInput 的 v-model，禁止输出 HTML value attribute。 */
const password = defineModel<string>('password', { required: true })
const confirmPassword = defineModel<string>('confirmPassword', { required: true })
/** 初设不会展示或校验此字段，默认空值仅供可选 v-model。 */
const currentPassword = defineModel<string>('currentPassword', { default: '' })
</script>

<template>
  <EFormItem v-if="requireCurrentPassword" label="当前密码" prop="currentPassword" required>
    <EInput v-model="currentPassword" type="password" name="current-password" autocomplete="current-password"
      placeholder="请输入当前密码" show-password :maxlength="CURRENT_PASSWORD_MAX_LENGTH" />
  </EFormItem>
  <EFormItem :label="passwordLabel" :prop="passwordProp" required>
    <EInput v-model="password" type="password" name="new-password" autocomplete="new-password"
      :placeholder="'至少 ' + policy.min_length + ' 位' + (policy.min_classes ? '，须含至少 ' + policy.min_classes + ' 类字符' : '')" show-password :maxlength="PASSWORD_MAX_LENGTH" />
  </EFormItem>
  <EFormItem label="确认密码" prop="confirmPassword" required>
    <EInput v-model="confirmPassword" type="password" name="confirm-password" autocomplete="new-password"
      placeholder="再次输入密码" show-password :maxlength="PASSWORD_MAX_LENGTH" />
  </EFormItem>
</template>
