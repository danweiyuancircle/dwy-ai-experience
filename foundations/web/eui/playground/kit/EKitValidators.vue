<script setup lang="ts">
import { computed, ref } from 'vue'
import { EPanel, EInput, ELabel, ETable } from '../../src/core'
import { isPhone, isEmail, isIdCard, isUrl, isRequired, minLength, maxLength, phoneSchema, emailSchema, idCardSchema, urlSchema, requiredSchema, minLengthSchema, maxLengthSchema } from '../../src/kit'

const value = ref('demo@example.com')
const rows = computed(() => {
  const input = value.value
  const rules = [
    ['必填', isRequired(input), requiredSchema],
    ['至少 6 个字符', minLength(input, 6), minLengthSchema(6)],
    ['最多 20 个字符', maxLength(input, 20), maxLengthSchema(20)],
    ['手机号', isPhone(input), phoneSchema],
    ['邮箱', isEmail(input), emailSchema],
    ['身份证格式', isIdCard(input), idCardSchema],
    ['网址', isUrl(input), urlSchema],
  ] as const
  return rules.map(([name, valid, schema]) => {
    const result = schema.safeParse(input)
    return { name, valid: valid ? '通过' : '未通过', message: result.success ? '—' : result.error.issues[0]?.message }
  })
})
</script>

<template>
  <EPanel title="字段校验" description="分别执行各条规则，请使用虚构数据。">
    <div class="grid gap-3">
      <ELabel for="kit-check">待校验文本</ELabel>
      <EInput id="kit-check" v-model="value" autocomplete="off" />
      <ETable :data="rows" row-key="name" :columns="[{key:'name', title:'规则'}, {key:'valid', title:'校验'}, {key:'message', title:'错误提示'}]" />
    </div>
  </EPanel>
</template>
