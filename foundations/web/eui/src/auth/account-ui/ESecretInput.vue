<script setup lang="ts">
import { useBlueLocale } from '../../core/locale'
import { ref } from 'vue'
import { Eye, EyeOff } from 'lucide-vue-next'
import { EInput, EButton } from '../../core/index'

const { t } = useBlueLocale()

defineOptions({inheritAttrs:false})
const value = defineModel<string>({ required:true })
const visible = ref(false)
</script>
<template>
  <div class="relative w-full min-w-0">
    <EInput v-bind="$attrs" v-model="value" :type="visible ? 'text' : 'password'" class="pr-10" />
    <EButton type="button" size="icon" variant="ghost" class="absolute inset-y-0 right-0" :aria-label="visible ? t('隐藏明文', 'Hide plain text') : t('显示明文', 'Show plain text')" @click="visible = !visible">
      <EyeOff v-if="visible" /><Eye v-else />
    </EButton>
  </div>
</template>
