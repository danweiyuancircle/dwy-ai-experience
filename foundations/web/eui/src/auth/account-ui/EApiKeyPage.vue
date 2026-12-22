<script setup lang="ts">
import { useBlueLocale } from '../../core/locale'
import { onMounted, ref, shallowRef } from 'vue'
import { EButton, EInput, ECheckbox, EDialog, ECard, ECardContent, ECardHeader, ECardTitle, useMessage } from '../../core/index'
import type { ApiKeyInfo, ApiKeyCreated, SdkKeyApi } from '../api-key/types'
import { copyText, formatDateTime, saveBlob, isApiBusinessError } from '../../kit'

const { t, locale } = useBlueLocale()

/** 普通用户只请求个人 SDK 凭证。管理员内容由宿主按授权注入 admin 插槽。 */
const props = defineProps<{api:SdkKeyApi}>()
const current = shallowRef<ApiKeyInfo|null>()
const url = ref('')
const fresh = shallowRef<ApiKeyCreated>()
const saved = ref(false)
const busy = ref(false)
const resetOpen = ref(false)
const confirmation = ref('')
const message = useMessage()
async function load() {
  busy.value = true
  try { current.value = (await props.api.getApiKey()).data }
  catch { current.value = undefined }
  finally { busy.value = false }
}
async function connection() {
  try { url.value = (await props.api.getSdkConnection()).data.base_url }
  catch { message.error(t('服务地址加载失败，请重试', 'Could not load the service URL. Try again.')) }
}
onMounted(() => { void load(); void connection() })
async function issue(reset:boolean) {
  if (busy.value || fresh.value || (reset && confirmation.value !== 'RESET')) return
  busy.value = true
  try {
    const result = reset ? await props.api.resetApiKey() : await props.api.createApiKey()
    saved.value = false
    fresh.value = result.data
    resetOpen.value = false
    await load()
  } catch (error) {
    message.error(isApiBusinessError(error) ? error.message : t('请刷新确认密钥状态', 'Refresh to check the key status'))
    resetOpen.value = false
    current.value = undefined
  } finally { busy.value = false }
}
async function copy(text:string) {
  try { await copyText(text); message.success(t('已复制', 'Copied')) }
  catch { message.error(t('复制失败，请手动复制', 'Copy failed. Copy the key manually.')) }
}
function download() {
  if (!fresh.value) return
  const {access_key,sign_secret} = fresh.value
  const content = 'Access Key,Secret Key\n' + access_key + ',' + sign_secret + '\n'
  saveBlob(new Blob([content],{type:'text/csv;charset=utf-8'}),'sdk-credentials-' + Date.now() + '.csv')
}
</script>
<template>
  <div class="grid items-start gap-6 lg:grid-cols-[minmax(0,2fr)_minmax(0,1fr)]">
    <div class="grid min-w-0 gap-6">
      <ECard>
        <ECardHeader><ECardTitle>{{ t('API 密钥', 'API key') }}</ECardTitle></ECardHeader>
        <ECardContent class="grid gap-5 text-sm">
          <div class="flex items-center justify-between gap-4 border-b pb-5">
            <div>{{ t('服务地址（base_url）', 'Service URL (base_url)') }}<p class="mt-2 break-all font-mono">{{ url || t('暂无服务地址', 'No service URL available') }}</p></div>
            <EButton size="sm" variant="outline" @click="url ? copy(url) : connection()">{{ url ? t('复制', 'Copy') : t('重试', 'Retry') }}</EButton>
          </div>
          <template v-if="current">
            <div class="flex items-center justify-between gap-4">
              <div>Access Key<p class="mt-2 break-all font-mono">{{ current.access_key }}</p></div>
              <EButton size="sm" variant="outline" @click="copy(current.access_key)">{{ t('复制', 'Copy') }}</EButton>
            </div>
            <div>Secret Key<p class="mt-2 break-all font-mono">{{ current.sign_secret_masked }}</p></div>
            <p class="text-muted-foreground">{{ t('完整值仅在创建或重置时展示一次，遗失后请重置密钥。', 'The full secret appears only when you create or reset the key. Reset the key if you lose it.') }}</p>
            <div class="grid gap-3 sm:grid-cols-2">
              <div>{{ t('创建时间', 'Created') }}<p>{{ t(formatDateTime(current.created_at), new Date(current.created_at).toLocaleString(locale)) }}</p></div>
              <div>{{ t('最后使用', 'Last used') }}<p>{{ current.last_used_at ? t(formatDateTime(current.last_used_at), new Date(current.last_used_at).toLocaleString(locale)) : t('从未使用', 'Never used') }}</p></div>
            </div>
            <EButton class="justify-self-start" variant="outline" :disabled="busy" @click="confirmation = ''; resetOpen = true">{{ t('重置密钥', 'Reset key') }}</EButton>
          </template>
          <div v-else-if="current === null" class="space-y-3 py-8 text-center">
            <p class="font-medium">{{ t('尚未创建 API 密钥', 'No API key yet') }}</p>
            <p class="text-muted-foreground">{{ t('创建后你就可以在 SDK 中访问数据接口', 'Create a key to access data through the SDK') }}</p>
            <EButton :loading="busy" @click="issue(false)">{{ t('创建 API 密钥', 'Create API key') }}</EButton>
          </div>
          <p v-else-if="busy" role="status">{{ t('正在读取密钥…', 'Loading key…') }}</p>
          <EButton v-else variant="outline" @click="load">{{ t('重新获取密钥状态', 'Refresh key status') }}</EButton>
        </ECardContent>
      </ECard>
      <slot name="admin" />
    </div>
    <ECard>
      <ECardHeader><ECardTitle>{{ t('凭证说明与安全规范', 'Credentials and security') }}</ECardTitle></ECardHeader>
      <ECardContent class="space-y-4 text-sm leading-6">
        <details><summary class="cursor-pointer">{{ t('Access Key 与 Secret Key', 'Access Key and Secret Key') }}</summary>{{ t('SDK 使用服务地址、公开标识 Access Key 和本地签名密钥 Secret Key。', 'The SDK uses the service URL, a public Access Key and a Secret Key for local signing.') }}</details>
        <details><summary class="cursor-pointer">{{ t('安全规范', 'Security guidelines') }}</summary>{{ t('不得在代码、日志、截图中暴露密钥，怀疑泄露时请立即重置。', 'Keep keys out of code, logs and screenshots. Reset the key immediately if you suspect a leak.') }}</details>
      </ECardContent>
    </ECard>
    <EDialog v-model:open="resetOpen" :title="t('重置 API 密钥', 'Reset API key')" max-width="520px">
      <p class="mb-4 text-sm">{{ t('当前 Access Key 将立即失效，所有使用旧密钥的 SDK 调用都会失败。输入 RESET 确认。', 'The current Access Key will stop working immediately. All SDK calls using it will fail. Type RESET to confirm.') }}</p>
      <EInput v-model="confirmation" :aria-label="t('输入 RESET 确认重置', 'Type RESET to confirm the reset')" :placeholder="t('在此输入 RESET', 'Type RESET here')" maxlength="20" />
      <template #footer>
        <EButton variant="outline" :disabled="busy" @click="resetOpen = false">{{ t('取消', 'Cancel') }}</EButton>
        <EButton variant="destructive" :loading="busy" :disabled="confirmation !== 'RESET'" @click="issue(true)">{{ t('确认重置', 'Confirm reset') }}</EButton>
      </template>
    </EDialog>
    <EDialog :open="!!fresh" :title="t('请立即保存 Secret Key', 'Save your Secret Key now')" :show-close="false" :close-on-click-modal="false" :close-on-press-escape="false" max-width="560px">
      <div v-if="fresh" class="grid gap-4 text-sm">
        <p role="alert" class="text-destructive">{{ t('关闭窗口后将无法再次查看 Secret Key。', 'You cannot view the Secret Key again after closing this dialog.') }}</p>
        <div v-for="[name,value] in [['Access Key',fresh.access_key],['Secret Key',fresh.sign_secret]]" :key="name" class="flex items-center justify-between gap-3">
          <div>{{ name }}<p class="break-all font-mono">{{ value }}</p></div>
          <EButton variant="outline" size="sm" @click="copy(value)">{{ t('复制', 'Copy') }}</EButton>
        </div>
        <ECheckbox v-model="saved" :label="t('我已妥善保存 Access Key 和 Secret Key', 'I have saved the Access Key and Secret Key securely')" />
      </div>
      <template #footer>
        <EButton variant="outline" @click="download">{{ t('下载 CSV', 'Download CSV') }}</EButton>
        <EButton :disabled="!saved" @click="saved && (fresh = undefined)">{{ t('确认并关闭', 'Confirm and close') }}</EButton>
      </template>
    </EDialog>
  </div>
</template>
