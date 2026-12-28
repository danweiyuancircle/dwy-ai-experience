<script setup lang="ts">
import { useBlueLocale } from '../../core/locale'
import { EButton, EDropdown, type DropdownMenuItem } from '../../core/index'

/** 行内操作用 v-if 控制可用性，EButton 绑定插槽的 button 参数。次要操作由 items 提供。 */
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
// 行内和菜单触发器共享同一份 EButton 参数，间距只由父容器提供。
const button = { variant: 'link', size: 'sm', class: 'px-0 max-sm:min-h-11 dark:text-[color:color-mix(in_oklab,var(--primary)_40%,var(--foreground))]' } as const
</script>

<template>
  <div v-if="$slots.default || items?.length" class="flex flex-nowrap items-center justify-start gap-4 whitespace-nowrap text-left" :inert="disabled || loading" @click.stop>
    <slot :button="button">
      <span v-if="!items?.length" class="text-muted-foreground">—</span>
    </slot>
    <EDropdown v-if="items?.length" :items="items" align="end" @select="!disabled && !loading && $emit('select', $event)">
      <EButton type="button" v-bind="button" :aria-label="ariaLabel" :disabled="disabled" :loading="loading">{{ t('更多', 'More') }}</EButton>
    </EDropdown>
  </div>
</template>
