<script setup lang="ts">
import { useBlueLocale } from '../../core/locale'
import { onMounted, ref } from 'vue'
import { ECard, ECardHeader, ECardTitle, ECardDescription, ECardContent, EButton, useMessage, useMessageBox } from '../../core/index'
import { copyText, formatDateTime, isApiBusinessError } from '../../kit'
import type { AdminKeyApi, KeyInfo } from '../api-key/types'
import ESecretInput from './ESecretInput.vue'

const { t, locale } = useBlueLocale()

/** 仅由已授权宿主挂载，完整密钥不写入状态缓存。 */
const props = defineProps<{api:AdminKeyApi}>()
const key = ref<KeyInfo|null>()
const secret = ref('')
const busy = ref(false)
const box = useMessageBox()
const message = useMessage()
async function load() {
  busy.value = true
  try { key.value = (await props.api.status()).data }
  catch { key.value = undefined }
  finally { busy.value = false }
}
onMounted(load)
async function update(action:'create'|'reset'|'revoke') {
  if (busy.value) return
  busy.value = true
  try {
    if (action !== 'create') {
      const reply = await box.confirm(t('旧密钥将立即失效，依赖它的自动化任务将停止访问。', 'The old key will stop working immediately. Automations that rely on it will lose access.'), action === 'reset' ? t('重置 AI Key', 'Reset AI Key') : t('撤销 AI Key', 'Revoke AI Key'))
      if (reply !== 'confirm') return
    }
    if (action === 'revoke') {
      await props.api.revoke()
      key.value = null
      message.success(t('AI Key 已撤销', 'AI Key revoked'))
    } else {
      const {data} = await props.api.issue(action)
      key.value = {suffix:data.suffix,created_at:data.created_at}
      secret.value = data.key
    }
  } catch (error) {
    key.value = undefined
    message.error(isApiBusinessError(error) ? error.message : t('操作结果未知，请刷新确认密钥状态', 'Outcome unknown. Refresh to check the key status.'))
  } finally { busy.value = false }
}
async function copy() {
  try { await copyText(secret.value); message.success(t('AI Key 已复制', 'AI Key copied')) }
  catch { message.error(t('复制失败，请手动复制', 'Copy failed. Copy the key manually.')) }
}
</script>
<template>
  <ECard>
    <ECardHeader>
      <ECardTitle>AI Key</ECardTitle>
      <ECardDescription>{{ t('可调用当前账号的全部业务接口，拥有管理员权限。仅交给可信工具，不要写入代码或对话。', 'This key grants administrator access to every business API for this account. Share it only with trusted tools. Keep it out of code and chats.') }}</ECardDescription>
    </ECardHeader>
    <ECardContent class="space-y-3 text-sm">
      <code>Authorization: Bearer &lt;AI Key&gt;</code>
      <div v-if="secret" class="flex flex-wrap gap-2">
        <p role="status">{{ t('完整密钥仅显示一次，请保存后关闭。', 'The full key appears only once. Save it before closing.') }}</p>
        <ESecretInput v-model="secret" readonly :aria-label="t('新 AI Key', 'New AI Key')" />
        <EButton variant="outline" @click="copy">{{ t('复制', 'Copy') }}</EButton>
        <EButton @click="secret = ''">{{ t('已保存，关闭', 'Saved, close') }}</EButton>
      </div>
      <div v-else-if="key" class="flex flex-wrap items-center gap-2">
        <span class="font-mono">••••{{ key.suffix }}</span>
        <span class="mr-auto text-muted-foreground">{{ t('创建于 ' + formatDateTime(key.created_at), 'Created ' + new Date(key.created_at).toLocaleString(locale)) }}</span>
        <EButton size="sm" variant="outline" :disabled="busy" @click="update('reset')">{{ t('重置', 'Reset') }}</EButton>
        <EButton size="sm" variant="outline" class="text-destructive" :disabled="busy" @click="update('revoke')">{{ t('撤销', 'Revoke') }}</EButton>
      </div>
      <div v-else-if="key === null"><EButton :loading="busy" @click="update('create')">{{ t('生成 AI Key', 'Generate AI Key') }}</EButton></div>
      <div v-else><EButton variant="outline" :loading="busy" @click="load">{{ busy ? t('加载中', 'Loading') : t('重新获取密钥状态', 'Refresh key status') }}</EButton></div>
    </ECardContent>
  </ECard>
</template>
