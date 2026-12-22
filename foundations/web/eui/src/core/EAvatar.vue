<script setup lang="ts">
import { Avatar, AvatarImage, AvatarFallback } from '../ui/avatar'
defineProps<{ fallback: string; src?: string; size?: 'sm' | 'default' | 'lg' }>()
</script>
<template>
  <Avatar :size="size"><AvatarImage v-if="src" :src="src" :alt="fallback" /><AvatarFallback>{{ fallback }}</AvatarFallback></Avatar>
</template>
