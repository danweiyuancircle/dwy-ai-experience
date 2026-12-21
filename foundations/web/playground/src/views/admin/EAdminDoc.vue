<script setup lang="ts">
import { computed, defineAsyncComponent, type Component } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { adminExamples } from '../../data/admin-catalog'
import EDemoBlock from '../../components/DemoBlock.vue'

const route = useRoute()
const router = useRouter()
const name = computed(() => String(route.params.component))
const scene = computed(() => adminExamples.find(item => Object.hasOwn(item.components, name.value)))
const views = import.meta.glob<Component>('./*.vue', { import: 'default' })
const examples = import.meta.glob('./*.vue', { query: '?raw', import: 'default', eager: true }) as Record<string, string>
const sources = import.meta.glob('../../../../eui/src/admin/components/**/*.vue', { query: '?raw', import: 'default', eager: true }) as Record<string, string>
const source = computed(() => Object.entries(sources).find(([path]) => path.endsWith('/' + name.value + '.vue'))?.[1])
const exampleProps = computed(() => {
  if (name.value === 'ERecordProfile') return { showProfile: true }
  if (name.value === 'EConfigFieldControl') return { fieldsOnly: true }
  return {}
})
const viewPath = computed(() => './' + scene.value?.view + '.vue')
const demo = computed(() => defineAsyncComponent(views[viewPath.value]))
</script>

<template>
  <div v-if="scene" :key="name" class="mx-auto max-w-5xl space-y-4">
    <ETypography as="h1" variant="h3" class="break-words">{{ scene.components[name][0] }} · {{ name }}</ETypography>
    <code class="block break-words text-sm">import { {{ name }} } from '@dwydev/eui/admin{{ scene.view === 'AdminDemoHost' ? '' : '/components' }}'</code>
    <ETypography variant="muted">{{ scene.components[name][1] }}</ETypography>
    <EDemoBlock page title="交互示例" :code="examples[viewPath]">
      <template #actions>
        <EButton as-child size="sm"><RouterLink :to="{ path: scene.preview, query: { doc: name } }">查看集成效果</RouterLink></EButton>
      </template>
      <iframe v-if="scene.view === 'AdminDemoHost'" :src="router.resolve(scene.preview).href" title="后台导航交互示例" class="h-[32rem] w-full rounded-lg border" />
      <component :is="demo" v-else v-bind="exampleProps" />
    </EDemoBlock>
    <details class="border-t py-4">
      <summary class="cursor-pointer text-sm font-medium">组件参数、插槽与实现</summary>
      <pre class="mt-3 overflow-auto rounded-md bg-muted p-4 text-sm"><code>{{ source }}</code></pre>
    </details>
  </div>
  <RouterLink v-else to="/eadmin">返回管理系统目录</RouterLink>
</template>
