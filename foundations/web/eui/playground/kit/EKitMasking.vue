<script setup lang="ts">
import { ref } from 'vue'
import { EPanel, EInput, ELabel } from '../../src/core'
import { maskPhone, maskEmail, maskIdCard, maskBankCard, maskName, maskAddress, maskIp, maskLicensePlate, maskText } from '../../src/kit'

const fields = ref([
  { name: '手机号', value: '13800000000', mask: maskPhone },
  { name: '邮箱', value: 'sample@example.com', mask: maskEmail },
  { name: '身份证号', value: '000000199001010000', mask: maskIdCard },
  { name: '银行卡号', value: '0000000012340000', mask: maskBankCard },
  { name: '姓名', value: '林小满', mask: maskName },
  { name: '地址', value: '浙江省杭州市示例路 88 号', mask: maskAddress },
  { name: 'IP 地址', value: '192.0.2.18', mask: maskIp },
  { name: '车牌号', value: '沪A00000', mask: maskLicensePlate },
  { name: '通用文本', value: '示例项目名称', mask: maskText },
])
</script>

<template>
  <EPanel title="字段脱敏" description="编辑虚构数据即可查看结果。短文本可能保留原文。">
    <div class="divide-y">
      <div v-for="(field, index) in fields" :key="field.name"
        class="grid min-w-0 gap-2 py-3 first:pt-0 last:pb-0 sm:grid-cols-[6rem_1fr_1fr] sm:items-center sm:gap-4">
        <ELabel :for="'kit-mask-' + index">{{ field.name }}</ELabel>
        <EInput :id="'kit-mask-' + index" v-model="field.value" autocomplete="off" maxlength="120" />
        <output class="min-w-0 font-mono text-sm break-all" :aria-label="field.name + '脱敏结果'">{{ field.mask(field.value) || '—' }}</output>
      </div>
    </div>
  </EPanel>
</template>
