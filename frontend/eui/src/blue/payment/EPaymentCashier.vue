<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref, watch } from 'vue'
import { useBlueLocale } from '../locale'
import { paymentChannelLabel, paymentStatusLabel } from './labels'
import QrcodeVue from 'qrcode.vue'
import { EAlert, EBadge } from '../index'
import { formatDateTime, now, useEventListener } from '../../kit'

import wechatPayLogo from '../../payment/assets/wechat-pay.svg'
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
} from '../../payment/model/constants'
import type { PaymentCashierProps } from '../../payment/model/types'

/** 宿主提供订单和查单接口，二维码仅在本地渲染。 */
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
const { t, locale } = useBlueLocale()
const channelName = computed(() => paymentChannelLabel(props.channel, locale.value))
const amountText = computed(() => {
  const yuan = props.amountFen / 100
  if (!/^en(?:-|$)/i.test(locale.value)) return '¥' + yuan.toFixed(2)
  return new Intl.NumberFormat(locale.value, { style: 'currency', currency: 'CNY' }).format(yuan)
})
const deadlineText = computed(() => {
  if (!props.expiresAt || invalidDeadline.value) return ''
  if (!/^en(?:-|$)/i.test(locale.value)) return formatDateTime(props.expiresAt)
  return new Date(props.expiresAt).toLocaleString(locale.value)
})
const statusLabel = computed(() => paymentStatusLabel(currentStatus.value, locale.value))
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
  <section class="payment-cashier grid min-w-0 justify-items-center gap-4 text-center" :data-status="currentStatus">
    <div v-if="channel === 'wechat'" class="flex items-center gap-2 rounded-md bg-[#07c160] px-4 py-2 text-white">
      <img :src="wechatPayLogo" :alt="t('微信支付', 'WeChat Pay')" class="h-6" />
      <span aria-hidden="true">{{ t('微信支付', 'WeChat Pay') }}</span>
    </div>
    <h2 class="font-medium"><slot name="title">{{ t(channelName + '扫码支付', 'Scan to pay with ' + channelName) }}</slot></h2>
    <p class="payment-amount text-3xl font-semibold tabular-nums">{{ amountText }}</p>
    <EBadge variant="outline" role="status" :class="badgeClass">{{ statusLabel }}</EBadge>
    <template v-if="currentStatus === PAYMENT_STATUS_PENDING">
      <p v-if="invalidDeadline" role="alert">{{ t('支付截止时间无效，暂无法展示付款码，请刷新订单。', 'Invalid payment deadline. Refresh the order to display the payment code.') }}</p>
      <p v-else-if="expired" role="status">{{ t('支付时限已到，正在核对订单状态，请勿继续扫码。', 'Payment time expired. Checking order status. Do not scan again.') }}</p>
      <template v-else>
        <p v-if="expiresAt" class="text-sm tabular-nums">{{ t('剩余支付时间', 'Time left to pay') }} {{ remainingTime }}</p>
        <div v-if="showQr" class="payment-qr max-w-full rounded-xl border bg-white p-4">
          <QrcodeVue role="img" :aria-label="t('付款二维码', 'Payment QR code')" :value="qrValue" :size="qrSize" level="M" render-as="svg" class="h-auto max-w-full" />
        </div>
        <p class="text-sm text-muted-foreground">{{ showQr ? t('请使用' + channelName + '扫一扫，在支付截止时间前完成付款。', 'Scan with ' + channelName + ' and pay before the deadline.') : t('暂无付款二维码', 'No payment QR code available') }}</p>
      </template>
      <p v-if="expiresAt && !invalidDeadline" class="text-sm text-muted-foreground">{{ t('支付截止', 'Payment deadline') }} {{ deadlineText }}</p>
    </template>
    <EAlert v-if="orderNoInvalid" variant="destructive" :description="t('订单号无效，已停止查询。', 'Invalid order number. Status checks have stopped.')" />
    <EAlert v-if="showPollHint" :description="t('暂时查不到支付结果，请稍后刷新订单核对。到账以支付通知为准。', 'Payment status is unavailable. Refresh the order later and check your payment notification for confirmation.')" />
    <p class="payment-order-no break-all text-xs text-muted-foreground">{{ t('订单号', 'Order number') }} {{ orderNo }}</p>
  </section>
</template>
