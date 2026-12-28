<script setup lang="ts">
import { useBlueLocale } from './locale'
import { computed, ref, watch } from 'vue'
import type { EAdminMenuItem } from './menu'
import EAppSidebar from './EAppSidebar.vue'
import { SidebarInset, SidebarProvider, SidebarTrigger } from '../ui/sidebar'
import { Breadcrumb, BreadcrumbItem, BreadcrumbLink, BreadcrumbList, BreadcrumbPage, BreadcrumbSeparator } from '../ui/breadcrumb'
import { Separator } from '../ui/separator'
const { t } = useBlueLocale()

/** 后台占满视口，页头与侧栏固定，正文独立滚动。顶栏展示路由名；pageHeader 仅放对象信息，actions 放业务操作。 */
const props = defineProps<{
  /** 站点名称，供品牌链接显示。 */
  title: string
  /** 品牌链接地址。 */
  home: string
  /** 宿主按权限筛选后的导航。 */
  menu: EAdminMenuItem[]
  /** 当前选中项，使用 menu 的 url。 */
  active: string
  /** 当前页名，用作默认面包屑末项。 */
  page: string
}>()
const content = ref<HTMLElement>()
watch([() => props.active, () => props.page], () => {
  if (content.value) content.value.scrollTop = 0
}, { flush: 'post' })
const group = computed(() => props.menu.find(item => item.children?.some(child => child.url === props.active)))
const leaf = computed(() => group.value?.children?.find(child => child.url === props.active))
/** 单页应用可在 navigate 中接管普通点击，组合键保留浏览器行为。 */
const emit = defineEmits<{ navigate: [url: string, event: MouseEvent] }>()
</script>

<template>
  <SidebarProvider class="h-dvh min-h-0 overflow-hidden">
    <EAppSidebar :title="title" :home="home" :menu="menu" :active="active" @navigate="(url, event) => emit('navigate', url, event)">
      <template #logo><slot name="logo" /></template>
      <template v-if="$slots.sidebar" #sidebar="scope"><slot name="sidebar" v-bind="scope" /></template>
      <template v-if="$slots.footer" #footer><slot name="footer" /></template>
    </EAppSidebar>
    <SidebarInset class="min-h-0 min-w-0">
      <header class="flex h-16 shrink-0 items-center justify-between gap-2 px-4 transition-[width,height] ease-linear group-has-data-[collapsible=icon]/sidebar-wrapper:h-12">
        <div class="flex min-w-0 items-center gap-2">
          <SidebarTrigger class="-ml-1" :aria-label="t('切换侧栏', 'Toggle sidebar')" />
          <Separator orientation="vertical" class="mr-2 data-[orientation=vertical]:h-4" />
          <slot name="breadcrumb" :page="page" :group="group" :leaf="leaf">
            <Breadcrumb class="min-w-0">
              <BreadcrumbList class="flex-nowrap">
                <template v-if="group">
                  <BreadcrumbItem class="hidden md:block">{{ group.title }}</BreadcrumbItem>
                  <BreadcrumbSeparator class="hidden md:block" />
                </template>
                <template v-if="leaf && leaf.title !== page">
                  <BreadcrumbItem class="hidden md:block">
                    <BreadcrumbLink :href="leaf.url" @click="emit('navigate', leaf.url, $event)">{{ leaf.title }}</BreadcrumbLink>
                  </BreadcrumbItem>
                  <BreadcrumbSeparator class="hidden md:block" />
                </template>
                <BreadcrumbItem class="min-w-0"><BreadcrumbPage class="truncate font-medium">{{ page }}</BreadcrumbPage></BreadcrumbItem>
              </BreadcrumbList>
            </Breadcrumb>
          </slot>
        </div>
        <div v-if="$slots.header" class="flex min-w-0 flex-1 items-center justify-end gap-2"><slot name="header" /></div>
        <slot name="user" />
      </header>
      <div ref="content" data-slot="admin-layout-content" class="min-h-0 flex-1 overflow-y-auto scroll-py-2">
        <div class="flex h-full min-w-0 flex-col gap-4 p-4 pt-2">
          <div v-if="$slots.pageHeader || $slots.actions" data-slot="admin-page-tools" class="flex shrink-0 flex-wrap items-center gap-2">
            <slot name="pageHeader" />
            <div v-if="$slots.actions" class="ml-auto flex flex-wrap items-center gap-2"><slot name="actions" /></div>
          </div>
          <slot />
        </div>
      </div>
    </SidebarInset>
  </SidebarProvider>
</template>
