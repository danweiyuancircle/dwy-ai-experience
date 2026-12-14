<script setup lang="ts">
import { ref } from 'vue'
import type { UploadFile } from '@dwydev/eui'
import source from './EAttachmentDemo.vue?raw'
import EDemoBlock from '../components/DemoBlock.vue'

const files = ref<UploadFile[]>([{ uid: '1', name: '会员名单.csv', status: 'success' }])
const preview = ref(false)
</script>

<template>
  <EDemoBlock title="附件 · EAttachment" description="files 复用 UploadFile，sizeLabel 展示文件大小。previewable、downloadable、removable 分别启用 preview、download、remove 事件。" :code="source">
    <EAttachment :files="files" removable previewable @preview="preview = !preview" @remove="files = []; preview = false" />
    <ECodeBlock v-if="preview" filename="会员名单.csv" code="姓名,部门&#10;李明,产品部" />
    <EButton v-if="!files.length" variant="outline" @click="files = [{ uid: '1', name: '会员名单.csv', status: 'success' }]">恢复附件</EButton>
  </EDemoBlock>
</template>
