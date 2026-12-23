<script setup lang="ts">
import { ChevronDown } from 'lucide-vue-next'
import {
  DropdownMenu, DropdownMenuContent, DropdownMenuLabel,
  DropdownMenuRadioGroup, DropdownMenuRadioItem, DropdownMenuTrigger,
} from '../../ui/dropdown-menu'
import { InputGroupButton } from '../../ui/input-group'

type Option = { label: string, value: string }

/** 模型和推理强度由宿主选择。未提供强度选项时仅展示模型菜单。 */
defineProps<{ models: readonly Option[], efforts?: readonly Option[], disabled?: boolean }>()
const model = defineModel<string>({ required: true })
const effort = defineModel<string>('effort')
</script>

<template>
  <div class="flex flex-wrap items-center gap-2">
    <DropdownMenu>
      <DropdownMenuTrigger as-child>
        <InputGroupButton type="button" size="sm" variant="outline" :disabled="disabled">
          {{ models.find(item => item.value === model)?.label ?? '选择模型' }} <ChevronDown />
        </InputGroupButton>
      </DropdownMenuTrigger>
      <DropdownMenuContent align="start" class="w-48">
        <DropdownMenuLabel>模型</DropdownMenuLabel>
        <DropdownMenuRadioGroup v-model="model">
          <DropdownMenuRadioItem v-for="item in models" :key="item.value" :value="item.value">
            {{ item.label }}
          </DropdownMenuRadioItem>
        </DropdownMenuRadioGroup>
      </DropdownMenuContent>
    </DropdownMenu>
    <DropdownMenu v-if="efforts?.length">
      <DropdownMenuTrigger as-child>
        <InputGroupButton type="button" size="sm" variant="outline" :disabled="disabled">
          推理强度 {{ efforts.find(item => item.value === effort)?.label }} <ChevronDown />
        </InputGroupButton>
      </DropdownMenuTrigger>
      <DropdownMenuContent align="start" class="w-36">
        <DropdownMenuLabel>推理强度</DropdownMenuLabel>
        <DropdownMenuRadioGroup v-model="effort">
          <DropdownMenuRadioItem v-for="item in efforts" :key="item.value" :value="item.value">
            {{ item.label }}
          </DropdownMenuRadioItem>
        </DropdownMenuRadioGroup>
      </DropdownMenuContent>
    </DropdownMenu>
  </div>
</template>
