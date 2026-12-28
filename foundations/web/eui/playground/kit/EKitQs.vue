<script setup lang="ts">
import { computed, ref } from 'vue'
import { EPanel, EInput, ELabel, ESwitch } from '../../src/core'
import { parse, stringify } from '../../src/kit'

const query = ref('?keyword=报表&tag=vue&tag=web&page=2')
const prefix = ref(true)
const parsed = computed(() => parse(query.value))
</script>

<template>
  <EPanel title="查询参数往返转换">
    <div class="grid gap-3">
      <ELabel for="kit-query">查询字符串</ELabel>
      <EInput id="kit-query" v-model="query" maxlength="2048" />
      <ELabel>解析结果</ELabel>
      <pre class="rounded-md bg-muted p-3 text-sm whitespace-pre-wrap break-all">{{ JSON.stringify(parsed, null, 2) }}</pre>
      <div class="flex items-center gap-2">
        <ESwitch id="kit-prefix" v-model="prefix" />
        <ELabel for="kit-prefix">编码时添加问号</ELabel>
      </div>
      <output class="rounded-md bg-muted p-3 font-mono text-sm break-all">{{ stringify(parsed, { addQueryPrefix: prefix }) || '空字符串' }}</output>
    </div>
  </EPanel>
</template>
