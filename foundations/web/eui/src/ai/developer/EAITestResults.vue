<script lang="ts">
/** 已运行的测试套件。失败用例必须提供 error，空字符串也计为失败。 */
export interface EAITestSuite {
  name: string
  tests: readonly { name: string, error?: string }[]
}
</script>

<script setup lang="ts">
import { Check, CircleX, FlaskConical } from 'lucide-vue-next'
import { computed } from 'vue'
import { TraceIcon, TraceLine, TraceTitle } from '../../ui/trace'
import EAICodeBlock from '../EAICodeBlock.vue'
import TraceDetails from './TraceDetails.vue'

/** 按套件展示测试结果，失败用例可单独展开。 */
const props = defineProps<{ suites: readonly EAITestSuite[] }>()
const tests = computed(() => props.suites.flatMap(suite => suite.tests))
const failed = computed(() => tests.value.filter(test => test.error !== undefined).length)
</script>

<template>
  <TraceDetails :title="`${tests.length} 项测试，${failed} 项失败`" :status="failed ? 'error' : undefined">
    <template #icon><FlaskConical /></template>
    <section v-for="suite in suites" :key="suite.name" class="space-y-2 py-1">
      <h4 class="text-sm font-medium text-foreground">{{ suite.name }}</h4>
      <template v-for="(test, index) in suite.tests" :key="index">
        <TraceDetails v-if="test.error !== undefined" :title="test.name" status="error">
          <template #icon><CircleX /></template>
          <EAICodeBlock :code="test.error" wrap />
        </TraceDetails>
        <TraceLine v-else><TraceIcon><Check /></TraceIcon><TraceTitle>{{ test.name }}</TraceTitle></TraceLine>
      </template>
    </section>
  </TraceDetails>
</template>
