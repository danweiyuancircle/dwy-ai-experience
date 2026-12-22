<script setup lang="ts">
import { Card, CardHeader, CardContent, CardTitle, CardDescription, CardAction, CardFooter } from '../ui/card'
defineProps<{ title?: string; description?: string }>()
</script>
<template>
  <Card>
    <CardHeader v-if="title || description || $slots.action || $slots.header">
      <slot name="header"><CardTitle v-if="title">{{ title }}</CardTitle><CardDescription v-if="description">{{ description }}</CardDescription></slot>
      <CardAction v-if="$slots.action"><slot name="action" /></CardAction>
    </CardHeader>
    <CardContent><slot /></CardContent>
    <CardFooter v-if="$slots.footer"><slot name="footer" /></CardFooter>
  </Card>
</template>
