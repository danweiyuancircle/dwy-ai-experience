<script setup lang="ts">
import { ECard, EInput, EButton } from '@dwydev/eui'
import { onMounted, ref } from 'vue'
import type { KeyInfo, AdminKeyApi } from './types'
import { formatDateTime, copyText, isApiBusinessError } from '@dwydev/ekit'
import { useMessage, useMessageBox } from '@dwydev/eui'

const props = defineProps<{ /** 已授权的管理员接口。 */ api: AdminKeyApi }>()
const message = useMessage()
const box = useMessageBox()
const current = ref<KeyInfo | null>(null)
const secret = ref('')
const busy = ref(false)
const failed = ref(false)

async function load() {
  busy.value = true
  try {
    current.value = (await props.api.status()).data
    failed.value = false
  } catch {
    failed.value = true
  } finally {
    busy.value = false
  }
}

async function change(action: 'create' | 'reset' | 'revoke') {
  if (busy.value) return
  if (action !== 'create') {
    const title = action === 'reset' ? '重置 AI Key' : '撤销 AI Key'
    if (await box.confirm('旧密钥将立即失效，使用它的自动化任务将停止访问。', title) !== 'confirm') return
  }
  busy.value = true
  try {
    if (action === 'revoke') {
      await props.api.revoke()
      current.value = null
      message.success('AI Key 已撤销')
      return
    }
    const { data } = await props.api.issue(action)
    current.value = { suffix: data.suffix, created_at: data.created_at }
    secret.value = data.key
  } catch (err) {
    message.error(isApiBusinessError(err) ? err.message : '操作结果未知，请刷新确认密钥状态')
    failed.value = true
  } finally {
    busy.value = false
  }
}

async function copy() {
  try {
    await copyText(secret.value)
    message.success('AI Key 已复制')
  } catch {
    message.error('复制失败，请手动复制')
  }
}

onMounted(load)
</script>

<template>
  <ECard title="AI Key">
    <div class="space-y-4">
      <p class="text-sm text-muted-foreground">
        可调用当前账号的全部业务接口，拥有管理员权限。仅交给可信工具，不要写入代码或对话。
      </p>
      <p class="break-all font-mono text-sm">Authorization: Bearer &lt;AI Key&gt;</p>
      <div v-if="secret" class="space-y-2">
        <p role="status" class="text-sm font-medium">完整密钥仅显示一次，请保存后关闭。</p>
        <div class="flex flex-wrap gap-2">
          <EInput :model-value="secret" aria-label="新 AI Key" type="password" show-password readonly
            class="min-w-0 flex-1 font-mono" />
          <EButton size="sm" variant="outline" @click="copy">复制</EButton>
          <EButton size="sm" @click="secret = ''">已保存，关闭</EButton>
        </div>
      </div>
      <EButton v-else-if="failed" variant="outline" size="sm" :loading="busy" @click="load">重新获取密钥状态</EButton>
      <div v-else-if="current" class="flex flex-wrap items-center gap-4">
        <span class="font-mono text-sm">••••{{ current.suffix }}</span>
        <span class="mr-auto text-sm text-muted-foreground">创建于 {{ formatDateTime(current.created_at) }}</span>
        <EButton variant="outline" size="sm" :disabled="busy" @click="change('reset')">重置</EButton>
        <EButton variant="outline" size="sm" class="text-destructive" :disabled="busy" @click="change('revoke')">撤销</EButton>
      </div>
      <EButton v-else size="sm" :loading="busy" @click="change('create')">生成 AI Key</EButton>
    </div>
  </ECard>
</template>
