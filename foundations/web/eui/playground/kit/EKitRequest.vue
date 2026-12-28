<script setup lang="ts">
import { ref, computed } from 'vue'
import { EPanel, EButton, EInput, ELabel, ESwitch } from '../../src/core'
import { unwrapPlugin, SUCCESS_CODE, isApiBusinessError, extractValidationErrors } from '../../src/kit'

const ok = ref(true)
const value = ref('演示项目')
const payload = computed(() => ok.value
  ? { code: SUCCESS_CODE, message: '', data: { name: value.value } }
  : { code: 'VALIDATION_ERROR', message: '校验失败', data: { errors: [{ field: 'body.name', message: value.value }] } })
const result = ref('')
async function run() {
  try {
    const response = await unwrapPlugin().onResponse!({ data: payload.value, config: {}, status: 200, statusText: 'OK', headers: {} })
    result.value = JSON.stringify(response.data, null, 2)
  } catch (error) {
    if (!isApiBusinessError(error)) throw error
    result.value = JSON.stringify({ code: error.ecode, fields: extractValidationErrors(error) }, null, 2)
  }
}
</script>

<template>
  <EPanel title="响应解包" description="仅在本地执行 unwrapPlugin，不发出网络请求。">
    <div class="grid gap-4">
      <div class="flex flex-wrap items-center gap-2">
        <ESwitch id="kit-ok" v-model="ok" @update:model-value="value = $event ? '演示项目' : '名称不能为空'; result = ''" />
        <ELabel for="kit-ok">成功响应</ELabel>
        <EInput v-model="value" class="min-w-0 flex-1 basis-48" :aria-label="ok ? '项目名称' : '校验消息'" @input="result = ''" />
        <EButton @click="run">执行解包</EButton>
      </div>
      <div class="grid gap-4 md:grid-cols-2">
        <div class="grid min-w-0 content-start gap-2"><ELabel>原始响应</ELabel><pre class="rounded-md bg-muted p-3 text-sm whitespace-pre-wrap break-all">{{ JSON.stringify(payload, null, 2) }}</pre></div>
        <div class="grid min-w-0 content-start gap-2"><ELabel>处理结果</ELabel><pre role="status" class="rounded-md bg-muted p-3 text-sm whitespace-pre-wrap break-all">{{ result || '等待执行' }}</pre></div>
      </div>
    </div>
  </EPanel>
</template>
