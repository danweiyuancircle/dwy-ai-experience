<script lang="ts">
/** path 在整棵树内唯一，提供 children 表示目录，包括空目录。 */
export interface EAIFileNode {
  name: string
  path: string
  children?: readonly EAIFileNode[]
}
</script>

<script setup lang="ts">
import { ChevronRight, File, Folder } from 'lucide-vue-next'
import { Button } from '../../ui/button'
import { Collapsible, CollapsibleContent, CollapsibleTrigger } from '../../ui/collapsible'

/** 通过 selected 控制选中的文件，选择事件返回完整路径。 */
defineProps<{ nodes: readonly EAIFileNode[], selected?: string }>()
defineEmits<{ select: [path: string] }>()
</script>

<template>
  <div class="flex min-w-0 flex-col">
    <template v-for="node in nodes" :key="node.path">
      <Collapsible v-if="node.children" default-open>
        <CollapsibleTrigger as-child>
          <Button type="button" variant="ghost" size="sm" class="group w-full justify-start font-normal">
            <ChevronRight class="group-aria-expanded:rotate-90" /><Folder /><span class="truncate">{{ node.name }}</span>
          </Button>
        </CollapsibleTrigger>
        <CollapsibleContent>
          <EAIFileTree class="ml-4" :nodes="node.children" :selected="selected" @select="$emit('select', $event)" />
        </CollapsibleContent>
      </Collapsible>
      <Button v-else type="button" variant="ghost" size="sm" class="justify-start font-normal aria-current:bg-muted"
        :aria-current="selected === node.path ? 'true' : undefined" @click="$emit('select', node.path)">
        <File /><span class="truncate">{{ node.name }}</span>
      </Button>
    </template>
  </div>
</template>
