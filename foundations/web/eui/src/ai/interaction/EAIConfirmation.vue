<script setup lang="ts">
import { ShieldQuestion } from 'lucide-vue-next'
import { Button } from '../../ui/button'
import { Item, ItemActions, ItemContent, ItemDescription, ItemMedia, ItemTitle } from '../../ui/item'

/** 仅通知宿主用户的决定。宿主负责执行操作，并在等待期间禁用或移除本组件。 */
defineProps<{ title: string, disabled?: boolean }>()
defineEmits<{ decide: [approved: boolean] }>()
</script>

<template>
  <Item variant="outline" size="sm">
    <ItemMedia variant="icon"><ShieldQuestion /></ItemMedia>
    <ItemContent>
      <ItemTitle>{{ title }}</ItemTitle>
      <ItemDescription v-if="$slots.default"><slot /></ItemDescription>
    </ItemContent>
    <ItemActions>
      <Button type="button" size="sm" variant="outline" :disabled="disabled" @click="$emit('decide', false)">拒绝</Button>
      <Button type="button" size="sm" :disabled="disabled" @click="$emit('decide', true)">允许</Button>
    </ItemActions>
  </Item>
</template>
