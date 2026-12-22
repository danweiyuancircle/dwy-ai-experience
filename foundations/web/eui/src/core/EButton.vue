<script setup lang="ts">
import { LoaderCircle } from 'lucide-vue-next'
import { useSlots, type Slots } from 'vue'
import { Button } from '../ui/button'
type ButtonProps = InstanceType<typeof Button>['$props']

/** 原生按钮加载时禁用。asChild 由调用方提供唯一子节点及其加载图标。 */
interface Props extends /* @vue-ignore */ ButtonProps {
  loading?: boolean
  disabled?: boolean
  asChild?: boolean
}
// 上游属性留在 $attrs，随根组件自动透传，避免维护两份运行时参数表。
const props = defineProps<Props>()
const slots: Slots = useSlots()

function guardClick(event: MouseEvent) {
  if (!props.loading && !props.disabled) return
  event.preventDefault()
  event.stopImmediatePropagation()
}
</script>

<template>
  <Button :as-child="asChild"
    :disabled="disabled || loading" :aria-busy="loading || undefined"
    :aria-disabled="disabled || loading || undefined" @click.capture="guardClick">
    <LoaderCircle v-if="loading && !asChild" class="animate-spin" aria-hidden="true" />
    <slot />
    <template v-for="name in Object.keys(slots).filter(key => key !== 'default')" #[name]="scope">
      <slot :name="name" v-bind="scope" />
    </template>
  </Button>
</template>
