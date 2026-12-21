<script setup lang="ts">
import { ref } from 'vue'
import source from './EFileTreeDemo.vue?raw'
import EDemoBlock from '../components/DemoBlock.vue'

const file = ref('users.csv')
const data = [{ key: 'root', label: '用户数据', children: ['users.csv', 'teams.csv'].map(key => ({ key, label: key })) }]
</script>

<template>
  <EDemoBlock title="文件树 · EFileTree" description="data 中的 key 在全树唯一，目录提供 children。v-model 仅接收选中文件的 key。" :code="source">
    <EFileTree v-model="file" :data="data" />
    <ETypography variant="muted">当前文件 {{ file }}</ETypography>
  </EDemoBlock>
</template>
