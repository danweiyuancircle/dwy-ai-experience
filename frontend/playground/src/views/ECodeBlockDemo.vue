<script setup lang="ts">
import { ref } from 'vue'
import source from './ECodeBlockDemo.vue?raw'
import EDemoBlock from '../components/DemoBlock.vue'

const code = ref('- status: pending\n+ status: completed')
</script>

<template>
  <EDemoBlock title="代码块 · ECodeBlock" description="code 接收纯文本，filename 或 language 显示标题。highlight 从 1 开始，line 插槽可接入语法高亮。" :code="source">
    <ECodeBlock filename="status.diff" :code="code" diff line-numbers :highlight="[2]" />
  </EDemoBlock>
</template>
