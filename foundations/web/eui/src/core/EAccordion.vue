<script setup lang="ts">
import { Accordion, AccordionItem, AccordionTrigger, AccordionContent } from '../ui/accordion'
defineProps<{ items: { key: string; title: string }[]; collapsible?: boolean }>()
</script>
<template>
  <Accordion type="single" :collapsible="collapsible">
    <AccordionItem v-for="item in items" :key="item.key" :value="item.key">
      <AccordionTrigger>{{ item.title }}</AccordionTrigger><AccordionContent><slot :name="item.key" /></AccordionContent>
    </AccordionItem>
  </Accordion>
</template>
