<script setup lang="ts">
import { computed, ref } from 'vue'
import { parse, stringify } from '@dwydev/eui/kit'
import EDemoBlock from '../../components/DemoBlock.vue'

const query = ref('?page=1&tag=a&tag=b')
const params = computed(() => parse(query.value))
</script>

<template>
  <EDemoBlock title="查询参数" description="编辑参数，查看解析对象与重新编码后的查询串。重复键默认解析为数组。"
    code="import { parse, stringify } from '@dwydev/eui/kit'
const params = parse('?page=1&amp;tag=a&amp;tag=b')
stringify(params, { addQueryPrefix: true })">
    <EInput v-model="query" :maxlength="1024" aria-label="查询参数" />
    <pre class="my-4 overflow-auto rounded-md bg-muted p-4 text-sm">{{ JSON.stringify(params, null, 2) }}</pre>
    <code class="break-all">{{ stringify(params, { addQueryPrefix: true }) }}</code>
  </EDemoBlock>
</template>
