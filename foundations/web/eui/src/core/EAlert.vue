<script setup lang="ts">
import { Alert, AlertTitle, AlertDescription } from '../ui/alert'
defineProps<{ title?: string; description?: string; variant?: 'default' | 'destructive' }>()
</script>
<template>
  <Alert :variant="variant"><AlertTitle v-if="title">{{ title }}</AlertTitle><AlertDescription><slot>{{ description }}</slot></AlertDescription></Alert>
</template>
