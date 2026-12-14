<!--
  API Key 管理页面
  展示当前 AK/masked SK，支持首次创建、重置（需输入 RESET 确认）
  创建/重置成功后通过对话框一次性展示完整 SK，并提供复制、CSV 下载、强制保存确认
-->
<script setup lang="ts">
import { ECard, EButton, EInput, ESeparator, EAccordion, EDialog, EAlert, ECheckbox } from '@dwydev/eui'
import { computed, onMounted, ref } from 'vue'
import { useMessage } from '@dwydev/eui'
import { Check, Copy, Download, KeyRound, Lock, RefreshCw, Server } from 'lucide-vue-next'
import { formatDateTime, copyText, formatTimestamp, isApiBusinessError, now, saveBlob } from '@dwydev/ekit'

import type { ApiKeyCreated, ApiKeyInfo, SdkKeyApi } from './types'

const props = defineProps<{
  /** SDK 密钥与服务地址,不得传入管理员凭据。 */
  api: SdkKeyApi
}>()

const message = useMessage()

/** 重置密钥时要求用户输入的确认文本，匹配成功才放行 */
const RESET_CONFIRM_TEXT = 'RESET'
/** 复制成功后图标/文案显示"已复制"的时长（毫秒） */
const COPY_FEEDBACK_MS = 1500
/** 当前账户已有的密钥（masked），null 表示尚未创建 */
const currentKey = ref<ApiKeyInfo | null>(null)
/** 平台下发的 SDK 初始化 base_url；空串表示后端尚未配置 */
const baseUrl = ref('')
/** 刚创建/重置产生的完整凭证，仅在对话框中展示一次 */
const newKey = ref<ApiKeyCreated | null>(null)
/** 拉取当前密钥状态 loading */
const isLoading = ref(false)
/** 创建接口 loading */
const isCreating = ref(false)
/** 重置确认对话框开关 */
const isResetConfirmOpen = ref(false)
/** 重置接口 loading */
const isResetting = ref(false)
/** 重置确认对话框中用户输入的文本 */
const resetConfirmText = ref('')
/** 用户是否已勾选"已妥善保存凭证"，未勾选禁止关闭对话框 */
const hasSavedCredentials = ref(false)
/** 当前处于"已复制"反馈态的字段，用于切换按钮图标 */
const copiedField = ref<'access_key' | 'sign_secret' | 'base_url' | null>(null)
/** 当前账户是否已拥有密钥 */
const hasKey = computed(() => currentKey.value !== null)
/** 用户输入的确认文本是否等于 RESET */
const isResetConfirmValid = computed(() => resetConfirmText.value === RESET_CONFIRM_TEXT)
/** 右栏折叠面板项:AK/SK 名词解释 + 安全规范,默认全部收起 */
const securityFaqItems = [
  { key: 'ak-vs-sk', title: 'Access Key 与 Secret Key' },
  { key: 'safety', title: '安全规范' },
]

/**
 * 拉取当前密钥信息（masked）
 */
async function fetchKey() {
  isLoading.value = true
  try {
    const response = await props.api.getApiKey()
    currentKey.value = response.data
  } finally {
    isLoading.value = false
  }
}

/**
 * 拉取平台下发的 SDK base_url。失败时静默(不影响密钥主流程),base_url 保持空串
 */
async function fetchSdkConnection() {
  try {
    const response = await props.api.getSdkConnection()
    baseUrl.value = response.data.base_url
  } catch {
    baseUrl.value = ''
  }
}

/**
 * 首次创建 API 密钥：调用后端，弹出完整凭证对话框并刷新当前密钥
 */
async function handleCreate() {
  isCreating.value = true
  try {
    const response = await props.api.createApiKey()
    newKey.value = response.data
    hasSavedCredentials.value = false
    await fetchKey()
    message.success('API 密钥已创建')
  } catch (err) {
    if (isApiBusinessError(err)) {
      message.error(err.message)
    } else {
      message.error('网络异常,请稍后重试')
    }
  } finally {
    isCreating.value = false
  }
}

/**
 * 打开重置确认对话框，清空上次的输入
 */
function openResetConfirm() {
  resetConfirmText.value = ''
  isResetConfirmOpen.value = true
}

/**
 * 执行重置：二次确认通过后，调用后端并弹出新凭证对话框
 */
async function handleReset() {
  if (!isResetConfirmValid.value) return
  isResetting.value = true
  try {
    const response = await props.api.resetApiKey()
    newKey.value = response.data
    hasSavedCredentials.value = false
    isResetConfirmOpen.value = false
    await fetchKey()
    message.success('API 密钥已重置')
  } catch (err) {
    if (isApiBusinessError(err)) {
      message.error(err.message)
    } else {
      message.error('网络异常,请稍后重试')
    }
  } finally {
    isResetting.value = false
  }
}

/**
 * 复制文本到剪贴板，并在 COPY_FEEDBACK_MS 后恢复按钮状态
 * @param value 要复制的字符串
 * @param field 当前复制的字段，用于按钮反馈态
 */
async function copyToClipboard(value: string, field: 'access_key' | 'sign_secret' | 'base_url') {
  try {
    await copyText(value)
    copiedField.value = field
    setTimeout(() => {
      if (copiedField.value === field) copiedField.value = null
    }, COPY_FEEDBACK_MS)
  } catch {
    message.error('复制失败，请手动选中复制')
  }
}

/**
 * Access Key 掩码展示：保留前 4 + 后 4，中间用 •••• 替代
 * @param ak Access Key 完整字符串，可能为 undefined
 * @returns 掩码后的字符串，空输入或长度不足 8 时原样返回
 */
function maskAccessKey(ak: string | undefined): string {
  if (!ak) return ''
  if (ak.length <= 8) return ak
  return `${ak.slice(0, 4)}••••${ak.slice(-4)}`
}

/**
 * 将新创建的凭证导出为 CSV 下载，文件名带时间戳避免覆盖
 */
function downloadCsv() {
  if (!newKey.value) return
  const csv = `Access Key,Secret Key\n${newKey.value.access_key},${newKey.value.sign_secret}\n`
  const blob = new Blob([csv], { type: 'text/csv;charset=utf-8' })
  const timestamp = formatTimestamp(now(), 'YYYY-MM-DD_HH-mm-ss')
  saveBlob(blob, `sdk-credentials-${timestamp}.csv`)
}

/**
 * 关闭新凭证对话框：必须勾选"已保存"后才允许关闭（防止误操作丢失 SK）
 */
function closeNewKeyDialog() {
  if (!hasSavedCredentials.value) return
  newKey.value = null
}

onMounted(() => {
  fetchKey()
  fetchSdkConnection()
})
</script>

<template>
  <div class="flex flex-col gap-6">
    <!-- 主区:当前凭证 / 空状态 + 凭证说明与安全规范(整宽单列) -->
    <div class="flex flex-col gap-6">
      <ECard v-if="hasKey && currentKey">
          <template #title>
            <span class="flex items-center gap-2">
              <KeyRound class="h-5 w-5 text-muted-foreground" />
              当前凭证
            </span>
          </template>
          <template #action>
            <EButton variant="outline" size="sm" :loading="isResetting" @click="openResetConfirm">
              <RefreshCw class="mr-1 h-4 w-4" />
              重置密钥
            </EButton>
          </template>
          <div class="space-y-6">
            <div>
              <div class="mb-2 flex items-center gap-2 text-sm font-medium">
                <Server class="h-4 w-4 text-muted-foreground" />
                服务地址（base_url）
              </div>
              <div v-if="baseUrl" class="flex items-center gap-2">
                <EInput :model-value="baseUrl" readonly class="flex-1 font-mono" />
                <EButton variant="outline" size="sm" @click="copyToClipboard(baseUrl, 'base_url')">
                  <component :is="copiedField === 'base_url' ? Check : Copy" class="mr-1 h-4 w-4" />
                  {{ copiedField === 'base_url' ? '已复制' : '复制' }}
                </EButton>
              </div>
              <div v-else class="rounded-md border border-input bg-muted px-4 py-2 text-sm text-muted-foreground">
                平台尚未配置服务地址,请联系管理员
              </div>
              <p class="mt-2 text-xs text-muted-foreground">
                SDK 初始化时填入 <span class="font-mono">base_url</span>。由平台统一下发,无需写死在代码中。
              </p>
            </div>
            <div>
              <div class="mb-2 text-sm font-medium">Access Key</div>
              <div class="flex items-center gap-2">
                <EInput
                  :model-value="currentKey.access_key"
                  type="password"
                  show-password
                  readonly
                  class="flex-1 font-mono"
                />
                <EButton variant="outline" size="sm" @click="copyToClipboard(currentKey.access_key, 'access_key')">
                  <component :is="copiedField === 'access_key' ? Check : Copy" class="mr-1 h-4 w-4" />
                  {{ copiedField === 'access_key' ? '已复制' : '复制' }}
                </EButton>
              </div>
            </div>
            <div>
              <div class="mb-2 text-sm font-medium">Secret Key</div>
              <div class="flex items-center gap-2">
                <div class="flex flex-1 items-center rounded-md border border-input bg-muted px-4 py-2 font-mono text-sm text-muted-foreground">
                  <Lock class="mr-2 h-4 w-4" />
                  <span>{{ currentKey.sign_secret_masked }}</span>
                </div>
              </div>
              <p class="mt-2 text-xs text-muted-foreground">完整值仅在创建/重置时展示一次，如已遗失请点击「重置密钥」重新生成</p>
            </div>
            <ESeparator />
            <div class="grid grid-cols-2 gap-4 text-sm">
              <div>
                <div class="text-muted-foreground">创建时间</div>
                <div class="mt-1 font-medium">{{ formatDateTime(currentKey.created_at) }}</div>
              </div>
              <div>
                <div class="text-muted-foreground">最后使用</div>
                <div class="mt-1 font-medium">{{ currentKey.last_used_at ? formatDateTime(currentKey.last_used_at) : '从未使用' }}</div>
              </div>
            </div>
          </div>
        </ECard>

        <ECard v-else-if="!isLoading">
          <div class="flex flex-col items-center justify-center gap-4 py-10 text-center">
            <div class="rounded-full bg-muted p-4">
              <KeyRound class="h-8 w-8 text-muted-foreground" />
            </div>
            <div>
              <div class="text-base font-medium">尚未创建 API 密钥</div>
              <p class="mt-1 text-sm text-muted-foreground">创建后你就可以在 SDK 中访问数据接口</p>
            </div>
            <EButton :loading="isCreating" @click="handleCreate">
              <KeyRound class="mr-1 h-4 w-4" />
              立即创建
            </EButton>
          </div>
        </ECard>

        <slot name="admin" />

        <ECard title="凭证说明与安全规范">
          <EAccordion :items="securityFaqItems" collapsible>
            <template #ak-vs-sk>
              <p>SDK 初始化需要三项:<span class="font-mono">base_url</span> + <span class="font-mono">access_key</span> + <span class="font-mono">sign_secret</span>。</p>
              <p class="mt-1"><span class="font-medium text-foreground">服务地址 base_url</span>:数据接口地址,由平台统一下发(不写死在 SDK 中,便于后续服务调整而无需升级 SDK)。</p>
              <p class="mt-1"><span class="font-medium text-foreground">Access Key</span>:公开标识符,SDK 请求时随 Header 传输,可以出现在代码中。</p>
              <p class="mt-1"><span class="font-medium text-foreground">Secret Key</span>:签名密钥,用于本地生成请求签名,<span class="font-medium text-destructive">必须严格保密</span>,仅在创建时展示一次。</p>
            </template>
            <template #safety>
              <ul class="list-disc space-y-1 pl-4 text-muted-foreground">
                <li>Secret Key 不要提交进 git 仓库</li>
                <li>不要在前端代码、日志或截图中暴露</li>
                <li>怀疑泄露立即点「重置密钥」吊销旧凭证</li>
              </ul>
            </template>
          </EAccordion>
        </ECard>
    </div>

    <EDialog :open="newKey !== null" title="密钥创建成功" max-width="560px" :show-close="false" :mask-closable="false">
      <template v-if="newKey">
        <EAlert variant="destructive" class="mb-4">
          <template #title>请立即保存 Secret Key</template>
          <p class="mt-1 text-sm">
            Secret Key 仅此一次展示，关闭窗口后将永久无法再次查看。请立即复制或下载凭证文件。
          </p>
        </EAlert>
        <div class="space-y-4">
          <div>
            <div class="mb-2 text-sm font-medium">Access Key</div>
            <div class="flex items-center gap-2">
              <EInput
                :model-value="newKey.access_key"
                type="password"
                show-password
                readonly
                class="flex-1 font-mono text-xs"
              />
              <EButton variant="outline" size="sm" @click="copyToClipboard(newKey.access_key, 'access_key')">
                <component :is="copiedField === 'access_key' ? Check : Copy" class="mr-1 h-4 w-4" />
                {{ copiedField === 'access_key' ? '已复制' : '复制' }}
              </EButton>
            </div>
          </div>
          <div>
            <div class="mb-2 text-sm font-medium">Secret Key</div>
            <div class="flex items-center gap-2">
              <EInput
                :model-value="newKey.sign_secret"
                type="password"
                show-password
                readonly
                class="flex-1 font-mono text-xs"
              />
              <EButton variant="outline" size="sm" @click="copyToClipboard(newKey.sign_secret, 'sign_secret')">
                <component :is="copiedField === 'sign_secret' ? Check : Copy" class="mr-1 h-4 w-4" />
                {{ copiedField === 'sign_secret' ? '已复制' : '复制' }}
              </EButton>
            </div>
          </div>
          <EButton variant="outline" class="w-full" @click="downloadCsv">
            <Download class="mr-1 h-4 w-4" />
            下载凭证 CSV 文件
          </EButton>
        </div>
        <ESeparator class="my-4" />
        <ECheckbox v-model="hasSavedCredentials">我已妥善保存 Access Key 和 Secret Key</ECheckbox>
      </template>
      <template #footer>
        <EButton :disabled="!hasSavedCredentials" @click="closeNewKeyDialog">确认并关闭</EButton>
      </template>
    </EDialog>

    <EDialog v-model:open="isResetConfirmOpen" title="重置 API 密钥" max-width="520px">
      <div class="space-y-6">
        <EAlert variant="destructive">
          <template #title>此操作不可撤销</template>
          <ul class="mt-1 list-disc space-y-1 pl-4 text-sm">
            <li>当前 Access Key 立即失效</li>
            <li>所有使用旧密钥的 SDK 调用会失败，需在代码中更新</li>
            <li>新的 Secret Key 仅在本次重置后展示一次</li>
          </ul>
        </EAlert>

        <div class="rounded-md border border-input bg-muted/50 p-4">
          <div class="text-xs text-muted-foreground">即将重置以下 Access Key</div>
          <div class="mt-1 font-mono text-sm">{{ maskAccessKey(currentKey?.access_key) }}</div>
        </div>

        <div class="flex flex-col gap-2">
          <div class="text-sm font-medium">
            请输入 <span class="font-mono font-bold text-destructive">RESET</span> 以确认
          </div>
          <EInput v-model="resetConfirmText" placeholder="在此输入 RESET" :maxlength="20" />
        </div>
      </div>
      <template #footer>
        <EButton variant="outline" @click="isResetConfirmOpen = false">取消</EButton>
        <EButton variant="destructive" :disabled="!isResetConfirmValid" :loading="isResetting" @click="handleReset">
          确认重置
        </EButton>
      </template>
    </EDialog>
  </div>
</template>
