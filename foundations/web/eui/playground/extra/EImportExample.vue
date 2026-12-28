<script setup lang="ts">
import { computed, ref } from 'vue'
import { EButton, ESelect, ETable, ETypography } from '../../src'
import { EImportWizard } from '../../src/admin/components'

const step = ref<1 | 2 | 3 | 4>(1)
const loaded = ref(false)
const source = [
  { id: 1, name: '林晓', alias: '小林', team: '产品' },
  { id: 2, name: '陈亦凡', alias: '', team: '设计' },
  { id: 3, name: '谢宁', alias: '小谢', team: '研发' },
]
const options = [{ label: '昵称', value: 'alias' }, { label: '姓名', value: 'name' }]
const field = ref('alias')
const columns = [{ key: 'name', title: '显示名' }, { key: 'team', title: '团队' }]
const preview = computed(() => source.map(row => {
  const name = field.value === 'alias' ? row.alias : row.name
  return { id: row.id, name, team: row.team, result: name ? '通过' : '缺少显示名' }
}))
const valid = computed(() => preview.value.filter(row => row.name))
const imported = ref<typeof valid.value>([])

function submit() {
  imported.value = valid.value
  step.value = 4
}

function reset() {
  step.value = 1
  loaded.value = false
  field.value = 'alias'
  imported.value = []
}
</script>

<template>
  <EImportWizard v-model:step="step" :ready="loaded && valid.length > 0" @submit="submit" @cancel="reset">
    <div v-if="step === 1" class="grid justify-items-start gap-3">
      <ETypography variant="muted">示例文件包含姓名、昵称和团队，部分成员没有昵称。</ETypography>
      <EButton variant="outline" :aria-pressed="loaded" @click="loaded = !loaded">
        {{ loaded ? '移除' : '选择' }} members.csv
      </EButton>
    </div>
    <div v-else-if="step < 4" class="grid gap-3">
      <div v-if="step === 2" class="flex flex-wrap items-center gap-2">
        <ETypography variant="small">显示名来源</ETypography>
        <ESelect v-model="field" aria-label="显示名来源" :options="options" class="w-40" />
      </div>
      <ETable :columns="[...columns, { key: 'result', title: '校验结果' }]" :data="preview" mobile-layout="stack" />
    </div>
    <ETable v-else :columns="columns" :data="imported" mobile-layout="stack" />
    <template #summary>
      <template v-if="step === 1">{{ loaded ? '已选择 ' + source.length + ' 条记录' : '请选择示例文件' }}</template>
      <template v-else-if="step === 4">本页已导入 {{ imported.length }} 条，完成后清空</template>
      <template v-else>有效 {{ valid.length }} 条，将跳过 {{ source.length - valid.length }} 条</template>
    </template>
  </EImportWizard>
</template>
