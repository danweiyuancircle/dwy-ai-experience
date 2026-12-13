<script setup lang="ts">
import { ref } from 'vue'

defineProps<{
  /** 示例标题。 */
  title: string
  /** 使用场景及交互提示。 */
  description?: string
  /** 可展开查看的示例源码。 */
  code?: string
  /** 整页实例自带容器，移除外层卡片并把源码入口放在预览之前。 */
  page?: boolean
}>()

const showCode = ref(false)
</script>

<template>
  <section v-if="page" class="mb-8 min-w-0 space-y-4">
    <header class="flex flex-wrap items-center justify-between gap-2">
      <ETypography variant="large" as="h2">{{ title }}</ETypography>
      <div class="flex items-center gap-2">
        <slot name="actions" />
        <EButton v-if="code" size="sm" variant="outline" :aria-expanded="showCode" @click="showCode = !showCode">
          {{ showCode ? '隐藏代码' : '查看代码' }}
        </EButton>
      </div>
    </header>
    <ETypography v-if="description" variant="muted">{{ description }}</ETypography>
    <pre v-if="showCode" class="overflow-auto rounded-md bg-muted p-4 text-sm"><code>{{ code }}</code></pre>
    <slot />
  </section>
  <div v-else class="mb-8 border rounded-lg overflow-hidden">
    <div class="p-4 border-b bg-muted/30">
      <h3 class="font-semibold text-base">{{ title }}</h3>
      <p v-if="description" class="text-sm text-muted-foreground mt-1">{{ description }}</p>
    </div>
    <div class="p-6">
      <slot />
    </div>
    <div v-if="code" class="border-t">
      <button
        class="w-full px-4 py-2 text-xs text-muted-foreground hover:text-foreground text-center hover:bg-muted/50 transition-colors"
        @click="showCode = !showCode"
      >
        {{ showCode ? '隐藏代码' : '查看代码' }}
      </button>
      <pre v-if="showCode" class="p-4 bg-muted/50 text-sm overflow-x-auto border-t"><code>{{ code }}</code></pre>
    </div>
  </div>
</template>
