<script setup lang="ts">
import { Tabs, TabsList, TabsTrigger, TabsContent } from '../ui/tabs'
const value = defineModel<string>()
defineProps<{ items: { key: string; label: string }[] }>()
</script>
<template>
  <Tabs v-model="value">
    <TabsList><TabsTrigger v-for="item in items" :key="item.key" :value="item.key">{{ item.label }}</TabsTrigger></TabsList>
    <TabsContent v-for="item in items" :key="item.key" :value="item.key"><slot :name="'tab-' + item.key" /></TabsContent>
  </Tabs>
</template>
