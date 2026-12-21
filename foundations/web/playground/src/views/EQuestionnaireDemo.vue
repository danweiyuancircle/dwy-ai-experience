<script setup lang="ts">
import { ref } from 'vue'
import source from './EQuestionnaireDemo.vue?raw'
import EDemoBlock from '../components/DemoBlock.vue'

const answers = ref<Record<string, string | number>>({})
const questions = [{ key: 'name', label: '负责人' }, { key: 'notify', label: '完成后通知？', options: [{ label: '是', value: 'yes' }, { label: '否', value: 'no' }] }]
</script>

<template>
  <EDemoBlock title="动态问卷 · EQuestionnaire" description="questions 通过 key 关联 v-model 的答案。传 options 为单选，省略则使用文本输入。" :code="source">
    <EQuestionnaire v-model="answers" :questions="questions" />
    <ECodeBlock language="JSON" :code="JSON.stringify(answers, null, 2)" />
  </EDemoBlock>
</template>
