<!--
  与业务无关的收银台。
  二维码由 qrcode.vue 在浏览器里画出，codeUrl 不交给第三方图片服务。
  宿主负责下单，把回对结果传进来；本组件只展示金额、码和流水状态。
-->
<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref, watch } from 'vue'
import QrcodeVue from 'qrcode.vue'
import { EAlert, EBadge } from '@dwydev/eui'
import { formatDateTime, now, useEventListener } from '@dwydev/ekit'

import wechatPayLogo from '../assets/wechat-pay.svg'
import {
  PAYMENT_POLL_ERROR_HINT_AFTER,
  PAYMENT_POLL_INTERVAL_MS,
  PAYMENT_QR_SIZE,
  PAYMENT_STATUS_PENDING,
  isPaymentOrderNo,
  isPaymentExpired,
  formatPaymentRemainingTime,
  parsePaymentTime,
  isTerminalPaymentStatus,
  paymentStatusClass,
  paymentStatusLabel,
  paymentChannelLabel,
} from '../model/constants'
import type { PaymentCashierProps } from '../model/types'

const props = withDefaults(defineProps<PaymentCashierProps>(), {
  pollIntervalMs: PAYMENT_POLL_INTERVAL_MS,
  pollErrorHintAfter: PAYMENT_POLL_ERROR_HINT_AFTER,
  qrSize: PAYMENT_QR_SIZE,
})

const emit = defineEmits<{
  /** 轮询看到的新状态。宿主用它刷新自己的业务，收银台不认识套餐。 */
  statusChange: [status: string]
}>()

/** 页面上的状态。轮询结果写这里，不回写 props。 */
const currentStatus = ref(props.status)
/** 连续查询失败次数。单次失败不打断扫码。 */
const pollErrorCount = ref(0)
const initialServerTime = parsePaymentTime(props.serverTime)
let serverClock = initialServerTime === null ? null : initialServerTime - (props.serverTimeReceivedAt ?? performance.now())
const currentTime = ref(serverClock === null ? now() : serverClock + performance.now())
let pollTimer: ReturnType<typeof setInterval> | null = null
let pollGeneration = 0

/** 待支付且有码才画。终态把码拿掉，避免付完还能再扫。 */
const showQr = computed(
  () => currentStatus.value === PAYMENT_STATUS_PENDING && Boolean(props.codeUrl) && !expired.value,
)
const expired = computed(() => isPaymentExpired(props.expiresAt, currentTime.value))
const invalidDeadline = computed(() => props.expiresAt !== null && parsePaymentTime(props.expiresAt) === null)
/** 只格式化服务端截止时间与当前时刻之差，后台暂停或系统校时后也不会累积误差。 */
const remainingTime = computed(() => formatPaymentRemainingTime(props.expiresAt, currentTime.value))
const qrValue = computed(() => props.codeUrl ?? '')
const amountText = computed(() => `¥${(props.amountFen / 100).toFixed(2)}`)
const statusLabel = computed(() => paymentStatusLabel(currentStatus.value))
const orderNoInvalid = computed(() => !isPaymentOrderNo(props.orderNo))
const showPollHint = computed(() => pollErrorCount.value >= props.pollErrorHintAfter)
/** 跟列表同一套色。outline 只留边框，底色由 class 盖掉。 */
const badgeClass = computed(() => paymentStatusClass(currentStatus.value))

/** 页面恢复后立即校正显示；此时不额外查询支付渠道。 */
function updateCurrentTime() {
  currentTime.value = Math.max(currentTime.value, serverClock === null ? now() : serverClock + performance.now())
}

watch(
  [() => props.expiresAt, currentStatus],
  ([expiresAt, status], _previous, onCleanup) => {
    updateCurrentTime()
    if (!expiresAt || status !== PAYMENT_STATUS_PENDING) return
    // 显示时钟与支付轮询独立，到期后仍等待服务端核对并确认关单。
    const timer = setInterval(updateCurrentTime, 1000)
    onCleanup(() => clearInterval(timer))
  },
  { immediate: true },
)
useEventListener(document, 'visibilitychange', updateCurrentTime)

/**
 * 查一次流水。失败只计数，微信通知仍会入账。
 */
async function tick() {
  const generation = pollGeneration
  updateCurrentTime()
  try {
    const response = await props.getPaymentOrder(props.orderNo)
    if (generation !== pollGeneration) return
    pollErrorCount.value = 0
    const serverTime = parsePaymentTime(response.data.server_time)
    if (serverTime !== null) {
      const nextClock = serverTime - performance.now()
      serverClock = serverClock === null ? nextClock : Math.max(serverClock, nextClock)
    }
    updateCurrentTime()
    const nextStatus = response.data.status
    if (nextStatus !== currentStatus.value) {
      currentStatus.value = nextStatus
      emit('statusChange', nextStatus)
    }
    if (isTerminalPaymentStatus(nextStatus)) stopPoll()
  } catch {
    if (generation !== pollGeneration) return
    pollErrorCount.value += 1
  }
}

/** 停掉轮询。卸载、终态、换订单号时调用。 */
function stopPoll() {
  // 终态、换单和卸载同时废弃在途响应，避免迟到的待支付结果重新展示付款码。
  pollGeneration += 1
  if (pollTimer === null) return
  clearInterval(pollTimer)
  pollTimer = null
}

/**
 * 订单号合法且未终态才查。
 * 先查一次，再按间隔查，避免打开后干等一个间隔。
 */
function startPoll() {
  stopPoll()
  if (orderNoInvalid.value) return
  if (isTerminalPaymentStatus(currentStatus.value)) return
  void tick()
  pollTimer = setInterval(() => {
    void tick()
  }, props.pollIntervalMs)
}

watch(
  () => props.orderNo,
  () => {
    const serverTime = parsePaymentTime(props.serverTime)
    serverClock = serverTime === null ? null : serverTime - (props.serverTimeReceivedAt ?? performance.now())
    currentTime.value = serverClock === null ? now() : serverClock + performance.now()
    currentStatus.value = props.status
    pollErrorCount.value = 0
    startPoll()
  },
)

onMounted(startPoll)

onUnmounted(stopPoll)
</script>

<template>
  <section class="payment-cashier flex flex-col items-center gap-4 p-2" :data-status="currentStatus">
    <div v-if="channel === 'wechat'" class="flex items-center gap-2 rounded-md bg-[#07c160] px-4 py-2 text-white">
      <img :src="wechatPayLogo" alt="微信支付" class="h-6 w-auto" width="98" height="87" />
      <span class="text-base font-medium" aria-hidden="true">微信支付</span>
    </div>
    <p v-else class="font-medium">{{ paymentChannelLabel(channel) }}支付</p>
    <div class="text-center">
      <h2 class="text-lg font-semibold">
        <slot name="title">{{ paymentChannelLabel(channel) }}扫码支付</slot>
      </h2>
      <p class="payment-amount mt-1 text-2xl font-semibold">{{ amountText }}</p>
    </div>
    <EBadge variant="outline" :class="badgeClass">{{ statusLabel }}</EBadge>
    <p
      v-if="expiresAt && currentStatus === PAYMENT_STATUS_PENDING && !expired"
      class="text-center text-sm font-medium tabular-nums"
    >
      剩余支付时间 {{ remainingTime }}
    </p>
    <!-- 白底固定：深色页面里黑模块扫不出来 -->
    <div v-if="showQr" class="payment-qr rounded-lg bg-white p-4">
      <QrcodeVue :value="qrValue" :size="qrSize" level="M" render-as="svg" />
    </div>
    <p v-else-if="currentStatus === PAYMENT_STATUS_PENDING && invalidDeadline" class="text-sm text-muted-foreground">
      支付截止时间无效，暂无法展示付款码，请刷新订单。
    </p>
    <p v-else-if="currentStatus === PAYMENT_STATUS_PENDING && expired" class="text-sm text-muted-foreground">
      支付时限已到，正在核对订单状态，请勿继续扫码。
    </p>
    <p v-else-if="currentStatus === PAYMENT_STATUS_PENDING" class="text-sm text-muted-foreground">
      暂无付款二维码
    </p>
    <p v-if="showQr" class="text-center text-sm text-muted-foreground">
      请使用{{ paymentChannelLabel(channel) }}扫一扫，在支付截止时间前完成付款。
    </p>
    <p v-if="expiresAt && !invalidDeadline && currentStatus === PAYMENT_STATUS_PENDING" class="text-center text-sm text-muted-foreground">
      支付截止 {{ formatDateTime(expiresAt) }}
    </p>
    <EAlert v-if="orderNoInvalid" variant="destructive" description="订单号无效，已停止查询。" />
    <EAlert
      v-if="showPollHint"
      description="暂时查不到支付结果，请稍后刷新订单核对。到账以微信支付通知为准。"
    />
    <p class="payment-order-no text-xs text-muted-foreground">订单号 {{ orderNo }}</p>
  </section>
</template>
