<script setup lang="ts">
import { useBlueLocale } from './locale'
import { computed, ref, watch } from 'vue'
import type { EAdminMenuItem } from './menu'
import EAppSidebar from './EAppSidebar.vue'
import { SidebarInset, SidebarProvider, SidebarTrigger } from '../ui/sidebar'
import { Breadcrumb, BreadcrumbItem, BreadcrumbLink, BreadcrumbList, BreadcrumbPage, BreadcrumbSeparator } from '../ui/breadcrumb'
import { Separator } from '../ui/separator'
const { t } = useBlueLocale()

/** 后台占满视口，页头与侧栏固定，正文独立滚动。url 和 active 使用同一套链接，header、footer 插槽承载业务操作。 */
const props = defineProps<{
  title: string
  home: string
  menu: EAdminMenuItem[]
  active: string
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
      <template v-if="$slots.footer" #footer><slot name="footer" /></template>
    </EAppSidebar>
    <SidebarInset class="min-h-0 min-w-0">
      <header class="flex h-16 shrink-0 items-center justify-between gap-2 px-4 transition-[width,height] ease-linear group-has-data-[collapsible=icon]/sidebar-wrapper:h-12">
        <div class="flex min-w-0 items-center gap-2">
          <SidebarTrigger class="-ml-1" :aria-label="t('切换侧栏', 'Toggle sidebar')" />
          <Separator orientation="vertical" class="mr-2 data-[orientation=vertical]:h-4" />
          <Breadcrumb>
            <BreadcrumbList>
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
              <BreadcrumbItem><BreadcrumbPage>{{ page }}</BreadcrumbPage></BreadcrumbItem>
            </BreadcrumbList>
          </Breadcrumb>
        </div>
        <div class="flex min-w-0 flex-1 items-center justify-end gap-2"><slot name="header" /></div>
      </header>
      <div ref="content" data-slot="admin-layout-content" class="min-h-0 flex-1 overflow-y-auto scroll-py-2">
        <div class="flex min-h-full min-w-0 flex-col gap-4 p-4 pt-2"><slot /></div>
      </div>
    </SidebarInset>
  </SidebarProvider>
</template>
