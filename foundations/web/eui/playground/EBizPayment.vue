<script setup lang="ts">
import { useBlueLocale } from '../src/core/locale'
import { computed, ref } from 'vue'
import { EButton, EPanel, useMessageBox } from '../src/core'
import { ESegmentedFilter } from '../src/admin/blocks'
import { EPaymentCashier, EPaymentDialog, useOrderCancellation, paymentStatusLabel, type PaymentOrderView } from '../src/payment/ui'

const open = ref(false)
const status = ref('pending')
const { locale } = useBlueLocale()
const options = computed(() => ['pending', 'success', 'failed', 'refund'].map(value => ({ value, label: paymentStatusLabel(value, locale.value) })))
const order = {
  orderNo: 'a1b2c3d4e5f64789a0b1c2d3e4f56789', channel: 'wechat', amountFen: 7920,
  codeUrl: 'EUI Playground · 演示订单，不可支付', expiresAt: new Date(Date.now() + 900000).toISOString(),
}
const createdAt = new Date().toISOString()
const cancel = useOrderCancellation({
  getPaymentOrder,
  closePaymentOrder() {
    status.value = 'failed'
    return getPaymentOrder()
  },
}, useMessageBox().confirm)
async function getPaymentOrder(): Promise<{ data: PaymentOrderView }> {
  return { data: {
    order_no: order.orderNo, user_id: 'demo', amount_fen: order.amountFen, status: status.value,
    channel: order.channel, channel_trade_no: null, code_url: order.codeUrl, description: '演示订单',
    created_at: createdAt, expires_at: order.expiresAt,
  } }
}
</script>

<template>
  <EPanel title="收银台" description="EPaymentCashier · EPaymentDialog">
    <div class="flex flex-wrap items-center gap-3">
      <ESegmentedFilter v-model="status" :options="options" label="订单状态" />
      <EButton variant="outline" @click="open = true">弹窗预览</EButton>
      <EButton v-if="status === 'pending'" variant="outline" @click="cancel(order.orderNo)">取消订单</EButton>
    </div>
    <p class="my-4 text-sm text-muted-foreground">二维码只包含演示文字，无法付款。</p>
    <EPaymentCashier v-if="!open" :key="status" v-bind="order" :status="status" :get-payment-order="getPaymentOrder" />
    <EPaymentDialog v-model:open="open" title="演示订单 · 无法付款">
      <EPaymentCashier v-bind="order" :status="status" :get-payment-order="getPaymentOrder" />
    </EPaymentDialog>
  </EPanel>
</template>
