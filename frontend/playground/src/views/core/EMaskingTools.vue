<script setup lang="ts">
import { ref } from 'vue'
import { maskPhone, maskEmail, maskName, maskIp, maskAddress, maskBankCard, maskLicensePlate, maskIdCard, maskText } from '@dwydev/eui/kit'
import EDemoBlock from '../../components/DemoBlock.vue'

const examples = ref([
  { name: 'maskPhone', value: '13800000000', run: maskPhone },
  { name: 'maskEmail', value: 'demo@example.com', run: maskEmail },
  { name: 'maskName', value: '林小晨', run: maskName },
  { name: 'maskIp', value: '192.0.2.18', run: maskIp },
  { name: 'maskAddress', value: '示例省示例市示例区示例街道1号', run: maskAddress },
  { name: 'maskBankCard', value: '0000000000000000', run: maskBankCard },
  { name: 'maskLicensePlate', value: '京A00000', run: maskLicensePlate },
  { name: 'maskIdCard', value: '000000200001010000', run: maskIdCard },
  { name: 'maskText', value: 'example text', run: (value: string) => maskText(value, 2, 2) },
])
</script>

<template>
  <EDemoBlock title="数据脱敏" description="使用虚构样本测试显示规则。不要输入真实个人信息。" code="import { maskEmail } from '@dwydev/eui/kit'
maskEmail('demo@example.com')">
    <div v-for="item in examples" :key="item.name" class="grid items-center gap-2 border-b py-3 last:border-0 sm:grid-cols-[9rem_1fr_1fr]">
      <code class="text-sm">{{ item.name }}</code>
      <EInput v-model="item.value" :aria-label="item.name" />
      <ETypography variant="small" class="break-all">{{ item.run(item.value) }}</ETypography>
    </div>
  </EDemoBlock>
</template>
