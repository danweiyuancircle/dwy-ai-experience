<script setup lang="ts">
import { Trace, TraceCollapsible, TraceCollapsibleContent, TraceCollapsibleTrigger, TraceIcon, TraceLine, TraceTitle } from '../../ui/trace'

defineProps<{ title: string, status?: 'running' | 'error' }>()
</script>

<template>
  <Trace>
    <TraceCollapsible>
      <TraceCollapsibleTrigger type="button">
        <TraceLine :status="status">
          <TraceIcon><slot name="icon" /></TraceIcon>
          <TraceTitle>{{ title }}</TraceTitle>
        </TraceLine>
      </TraceCollapsibleTrigger>
      <TraceCollapsibleContent><slot /></TraceCollapsibleContent>
    </TraceCollapsible>
  </Trace>
</template>
