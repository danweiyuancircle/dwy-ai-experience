<script setup lang="ts">
import { ConfigProvider } from 'reka-ui'
import { Toaster } from 'vue-sonner'
import { computed, inject, provide } from 'vue'
import { blueLocaleKey } from './locale'

/** BCP 47 语言标签，默认继承父级或 zh-CN。内置中英文，业务文案由调用方提供。 */
const props = defineProps<{ locale?: string }>()
const parent = inject(blueLocaleKey, undefined)
const locale = computed(() => props.locale ?? parent?.value ?? 'zh-CN')
provide(blueLocaleKey, locale)
</script>
<template><ConfigProvider :locale="locale"><slot /><Toaster v-if="!parent" /></ConfigProvider></template>
