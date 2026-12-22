<script setup lang="ts">
import { Empty, EmptyHeader, EmptyTitle, EmptyDescription } from '../ui/empty'
defineProps<{ title?: string; description?: string }>()
</script>
<template>
  <Empty><EmptyHeader><EmptyTitle v-if="title">{{ title }}</EmptyTitle><EmptyDescription v-if="description">{{ description }}</EmptyDescription></EmptyHeader><slot /></Empty>
</template>
