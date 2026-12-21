<script setup lang="ts">
import type { EFileTreeProps } from './types'
import { Folder, FileText } from 'lucide-vue-next'
import { EButton } from '../button'
defineProps<EFileTreeProps>()
defineEmits<{ 'update:modelValue': [key: string] }>()
</script>
<template>
  <ul class="space-y-1 text-sm">
    <li v-for="entry in data" :key="entry.key">
      <details v-if="entry.children" open>
        <summary class="cursor-pointer break-all py-2"><Folder class="mr-2 inline size-4" />{{ entry.label }}</summary>
        <EFileTree class="pl-4" :data="entry.children" :model-value="modelValue" @update:model-value="$emit('update:modelValue', $event)" />
      </details>
      <EButton type="button" v-else class="w-full justify-start" :variant="modelValue === entry.key ? 'secondary' : 'ghost'"
        :aria-pressed="modelValue === entry.key" @click="$emit('update:modelValue', entry.key)">
        <FileText /><span class="truncate">{{ entry.label }}</span>
      </EButton>
    </li>
  </ul>
</template>
