<script setup lang="ts">
import { computed, ref } from 'vue'
import { EPanel, EButton, ELabel, ETextarea } from '../../src/core'
import { saveBlob, formatFileSize } from '../../src/kit'

const value = ref('项目进度\n完成任务 12 项\n剩余任务 3 项')
const file = computed(() => new Blob([value.value], { type: 'text/plain;charset=utf-8' }))
</script>

<template>
  <EPanel title="生成文本文件" description="浏览器直接创建 UTF-8 文件，内容不会上传。">
    <div class="grid gap-3">
      <ELabel for="kit-file">文件内容</ELabel>
      <ETextarea id="kit-file" v-model="value" rows="5" />
      <div class="flex flex-wrap items-center justify-between gap-3">
        <output class="tabular-nums text-sm">{{ Array.from(value).length }} 个字符 · {{ file.size }} 字节 · {{ formatFileSize(file.size) }}</output>
        <EButton @click="saveBlob(file, 'example.txt')">下载 example.txt</EButton>
      </div>
    </div>
  </EPanel>
</template>
