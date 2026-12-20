<script setup lang="ts">
import { computed, nextTick, ref, watch } from 'vue'
import { Check, ChevronLeft, ChevronRight, Copy, Layers, Menu, RotateCcw, Grid2X2 } from 'lucide-vue-next'
import { EBadge, EButton, EEmpty, EInput, ESelect, ESheet, ESwitch, useMessage } from '../../src/blue'
import { entries, library } from './library'
import ESample from './ESample.vue'
import { shapes } from './shapes'

/** 省略组件名时展示概览，详情与概览共享目录和形态。 */
const props = defineProps<{ componentName?: string }>()
const base = '#/play/components'
const name = computed(() => props.componentName)
const current = computed(() => entries.find(item => item.name === name.value))
const shape = ref('')
const position = computed(() => entries.findIndex(item => item.name === name.value))
const query = ref('')
const filtered = computed(() => entries.filter(item =>
  [item.label, item.name, item.group].some(value => value.toLowerCase().includes(query.value.trim().toLowerCase()))))
const groups = computed(() => Object.keys(library).map(group => ({
  group, items: filtered.value.filter(item => item.group === group),
})).filter(group => group.items.length))
const drawer = ref(false)
const disabled = ref(false)
const loading = ref(false)
const size = ref<'sm' | 'default' | 'lg'>('default')
const sizes = [{label:'小',value:'sm'}, {label:'默认',value:'default'}, {label:'大',value:'lg'}]
const hasTrigger = computed(() => ['EDialog','EConfirmDialog','ESheet','EPopover','ETooltip','EDropdown','useMessage','useMessageBox','EFormDialog','EButton'].includes(name.value ?? ''))
const canDisable = computed(() => hasTrigger.value || current.value?.group === '表单' || ['EInput','ELabel','EPanel'].includes(name.value ?? ''))
const revision = ref(0)
const copied = ref(false)
const message = useMessage()
const code = computed(() => "import { " + name.value + " } from '@dwydev/eui/blue'")
const visible = computed(() => current.value ? [{ group: current.value.group, items: [current.value] }] : groups.value)
async function copy() {
  try {
    await navigator.clipboard.writeText(code.value)
    copied.value = true
  } catch { message.error('无法访问剪贴板，请选择代码复制') }
}
function reset() {
  disabled.value = loading.value = false
  size.value = 'default'
  if (current.value) shape.value = shapes[current.value.name][0]
  revision.value++
}
watch(shape, () => {
  disabled.value = loading.value = false
  size.value = 'default'
})
watch(code, () => { copied.value = false })
function openFirst() {
  if (!filtered.value[0]) return
  drawer.value = false
  location.hash = base + '/' + filtered.value[0].name
}
watch(name, async () => {
  drawer.value = false
  reset()
  await nextTick()
  document.title = (current.value?.label ?? '组件概览') + ' · EUI Blue'
  document.querySelector('aside a[aria-current="page"]')?.scrollIntoView({block:'nearest'})
}, { immediate: true })
</script>

<template>

    <header class="sticky top-0 z-30 flex min-h-16 flex-wrap items-center gap-2 border-b bg-background px-4 py-2 sm:gap-6">
      <EButton variant="ghost" size="icon-sm" class="size-10 lg:hidden" aria-label="组件目录" @click="drawer = true"><Menu /></EButton>
      <a class="flex items-center gap-2 font-semibold tracking-tight lg:w-56" href="/#/play"><Layers class="size-7 rounded-lg bg-primary p-1 text-primary-foreground" />EUI Blue</a>
      <a :href="base" class="hidden items-center gap-2 text-sm font-medium sm:flex" :class="!name && 'text-primary'"><Grid2X2 class="size-4" />组件概览</a>
      <div class="ml-auto flex items-center gap-3 text-sm">
        <a href="/#/play/admin" class="hidden hover:text-primary md:inline">业务组件</a>
        <a href="/#/admin" class="hidden hover:text-primary md:inline">管理系统</a>
        <slot />
      </div>
    </header>
    <div class="mx-auto flex max-w-[1600px]">
      <component :is="drawer ? ESheet : 'aside'" v-bind="drawer ? { open: true, title: '组件目录', side: 'left', 'aria-describedby': undefined } : {}"
        :class="drawer ? 'gap-0 pb-4' : 'sticky top-16 hidden h-[calc(100dvh-4rem)] w-64 shrink-0 flex-col border-r bg-sidebar lg:flex'" @update:open="drawer = $event">
        <div class="p-4">
          <EInput v-model="query" type="search" placeholder="搜索组件或名称" aria-label="搜索组件" @keydown.enter="openFirst" />
        </div>
        <nav class="min-h-0 flex-1 overflow-y-auto px-3 pb-6">
          <a :href="base" class="mb-5 flex items-center gap-2 rounded-md px-3 py-2 text-sm hover:bg-sidebar-accent" :class="!name && 'bg-sidebar-accent font-semibold'" @click="drawer = false"><Grid2X2 class="size-4" />组件概览</a>
          <div v-for="group in groups" :key="group.group" class="mb-5">
            <h2 class="mb-1 flex justify-between px-3 text-xs font-medium text-muted-foreground">{{ group.group }}<span>{{ group.items.length }}</span></h2>
            <a v-for="item in group.items" :key="item.name" :href="base + '/' + item.name"
              :aria-current="item.name === name ? 'page' : undefined" @click="drawer = false"
              class="flex items-center justify-between gap-1 rounded-md px-3 py-2 text-sm max-lg:min-h-11 hover:bg-sidebar-accent aria-[current=page]:bg-sidebar-accent aria-[current=page]:font-semibold">
              {{ item.label }}<span class="text-xs text-muted-foreground">{{ item.name }}</span>
            </a>
          </div>
          <EEmpty v-if="!groups.length" title="未找到组件" />
        </nav>
      </component>
      <main class="min-w-0 flex-1 p-4 md:p-8">
        <EEmpty v-if="name && !current" title="未找到组件"><a :href="base">返回概览</a></EEmpty>
        <template v-else>
          <div class="mb-5 flex items-center gap-2 text-sm text-muted-foreground">
            <a href="#/play" class="hover:text-primary">全部示例</a><ChevronRight class="size-4" />
            <a :href="base" class="hover:text-primary">基础组件</a>
            <template v-if="current"><ChevronRight class="size-4" />{{ current.group }}</template>
          </div>
          <div class="mb-6 flex flex-wrap items-center gap-3">
            <h1 class="text-2xl font-semibold tracking-tight">{{ current?.label ?? '组件概览' }}</h1>
            <EBadge variant="secondary">{{ name ?? filtered.length + ' 项' }}</EBadge>
            <div v-if="current" class="ml-auto flex gap-2">
              <EButton v-if="position > 0" variant="outline" size="icon-sm" class="max-sm:size-10" as-child><a :href="base+'/'+entries[position-1].name" aria-label="上一个组件"><ChevronLeft /></a></EButton>
              <EButton v-if="position < entries.length-1" variant="outline" size="icon-sm" class="max-sm:size-10" as-child><a :href="base+'/'+entries[position+1].name" aria-label="下一个组件"><ChevronRight /></a></EButton>
            </div>
          </div>
          <div v-if="current" class="mb-8 grid items-start gap-4 xl:grid-cols-[minmax(0,1fr)_17rem]">
            <section class="min-w-0 overflow-hidden rounded-xl border">
              <div class="flex items-center justify-between border-b px-4 py-2 text-sm font-medium">
                组件预览
                <EButton variant="ghost" size="sm" @click="reset"><RotateCcw />重置</EButton>
              </div>
              <div class="flex min-h-36 items-center overflow-auto p-4 sm:min-h-64 sm:p-5">
                <ESample :key="current.name+shape+revision" :name="current.name" :shape :disabled :size :loading />
              </div>
              <div class="flex items-center justify-between gap-3 border-t bg-muted/40 px-4 py-2 text-sm">
                <code class="whitespace-pre-wrap break-all max-sm:text-xs">{{ code }}</code>
                <EButton variant="ghost" size="sm" @click="copy"><Check v-if="copied" /><Copy v-else />{{ copied ? '已复制' : '复制导入' }}</EButton>
              </div>
            </section>
            <section class="min-w-0 space-y-3 rounded-xl border p-4 sm:p-5">
              <h2 class="font-semibold">属性调试</h2>
              <div class="grid gap-2 text-sm">形态
                <ESelect v-model="shape" class="w-full" :options="shapes[current.name].map(value => ({value, label:value}))" aria-label="形态" />
              </div>
              <div v-if="(hasTrigger || name === 'EAvatar') && !['尺寸','图标按钮'].includes(shape)" class="grid gap-2 text-sm">尺寸
                <ESelect v-model="size" class="w-full" :options="sizes" aria-label="尺寸" />
              </div>
              <ESwitch v-if="canDisable && !shape.startsWith('禁用')" v-model="disabled" label="禁用" />
              <ESwitch v-if="name === 'EButton' && shape !== '加载中'" v-model="loading" label="加载中" />
              <p v-if="current.group === '卡片'" class="text-sm text-muted-foreground">轮廓标出当前组件在卡片中的位置。</p>
            </section>
          </div>
          <div v-for="group in visible" :key="group.group" class="mb-10">
            <h2 class="mb-4 text-lg font-semibold">{{ current ? '常用形态' : group.group }}</h2>
            <section v-for="item in group.items" :key="item.name" class="mb-5 overflow-hidden rounded-xl border">
              <a v-if="!current" :href="base+'/'+item.name" class="flex items-center gap-2 border-b bg-muted/40 px-5 py-3 text-sm font-semibold hover:text-primary">
                {{ item.label }}<span class="font-normal text-muted-foreground">{{ item.name }}</span>
                <span class="ml-auto text-xs font-normal">{{ shapes[item.name].length }} 种形态</span><ChevronRight class="size-4" />
              </a>
              <div class="grid gap-px bg-muted/40" :class="['ETable','EDataTable','EPagination','EAdminLayout','EPageHeader'].includes(item.name) ? '2xl:grid-cols-2' : 'md:grid-cols-2 xl:grid-cols-3'">
                <div v-for="example in shapes[item.name]" :key="item.name + example" class="min-w-0 bg-background p-3 sm:p-5 outline outline-border">
                  <p class="mb-2 text-sm text-muted-foreground sm:mb-4">{{ example }}</p>
                  <div class="flex min-h-16 items-center overflow-auto p-2">
                    <ESample :name="item.name" :shape="example" :disabled="false" :loading="false" size="default" />
                  </div>
                </div>
              </div>
            </section>
          </div>
          <EEmpty v-if="!visible.length" title="未找到组件" />
        </template>
      </main>
    </div>
</template>
