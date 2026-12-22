<script setup lang="ts">
import { useBlueLocale } from '../../core/locale'
import { EButton, EDropdown, type DropdownMenuItem } from '../../core/index'

/** 行内常用操作放默认插槽，菜单选择只回传 key，由调用方关联当前记录。 */
defineProps<{
  /** 传入单层菜单项，列表为空时隐藏菜单。 */
  items?: DropdownMenuItem[]
  /** 菜单按钮的可访问名称，建议包含记录名称。 */
  ariaLabel?: string
  /** 禁用整组操作，包括默认插槽。 */
  disabled?: boolean
  /** 等待请求完成时阻止重复操作。 */
  loading?: boolean
}>()
defineEmits<{ select: [key: string] }>()
const { t } = useBlueLocale()
</script>

<template>
  <div v-if="$slots.default || items?.length" class="inline-flex items-center gap-2" :inert="disabled || loading" @click.stop>
    <slot />
    <EDropdown v-if="items?.length" :items="items" align="end" @select="!disabled && !loading && $emit('select', $event)">
      <EButton type="button" variant="outline" size="sm" :aria-label="ariaLabel" :disabled="disabled" :loading="loading">{{ t('操作', 'Actions') }}</EButton>
    </EDropdown>
  </div>
</template>
