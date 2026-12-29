<script setup lang="ts">
import { useBlueLocale } from './locale'
import { ref, watch } from 'vue'
import { ChevronRight } from 'lucide-vue-next'
import type { EAdminMenuItem } from './menu'
import { Collapsible, CollapsibleContent, CollapsibleTrigger } from '../ui/collapsible'
import { Sidebar, SidebarContent, SidebarFooter, SidebarGroup, SidebarHeader, SidebarMenu, SidebarMenuButton, SidebarMenuItem, SidebarMenuSub, SidebarMenuSubButton, SidebarMenuSubItem, SidebarRail, useSidebar } from '../ui/sidebar'
const { t } = useBlueLocale()

const props = defineProps<{ title: string; home: string; menu: EAdminMenuItem[]; active: string }>()
const emit = defineEmits<{ navigate: [url: string, event: MouseEvent] }>()
const { setOpenMobile, isMobile, open, setOpen } = useSidebar()
// 选中与悬停共用 shadcn 侧栏强调色，以字重区分当前页。
const currentLink = 'data-[active=true]:font-semibold'
const content = ref<InstanceType<typeof SidebarContent>>()
// 仅定位本侧栏中的当前链接，移动端抽屉挂载后也需要定位。
watch([content, () => props.active, open], ([sidebar]) => {
  // 分组切换后，等待折叠区卸载旧菜单再测量位置。
  if (sidebar) requestAnimationFrame(() => {
    content.value?.$el.querySelector('[aria-current="page"]')?.scrollIntoView?.({ block: 'nearest' })
  })
}, { flush: 'post' })
const expanded = ref<string>()
watch([() => props.active, () => props.menu.find(item => item.children?.some(child => child.url === props.active))?.url],
  ([, group]) => { expanded.value = group }, { immediate: true })

function toggle(url: string, show: boolean) {
  if (!isMobile.value && !open.value) {
    setOpen(true)
    show = true
  }
  expanded.value = show ? url : undefined
}

function follow(url: string, event: MouseEvent) {
  emit('navigate', url, event)
  setOpenMobile(false)
}
</script>

<template>
  <Sidebar collapsible="icon">
    <SidebarHeader>
      <SidebarMenu><SidebarMenuItem>
        <SidebarMenuButton as-child size="lg">
          <a :href="home" :aria-label="title" @click="follow(home, $event)">
            <slot name="logo" />
            <span class="truncate font-semibold">{{ title }}</span>
          </a>
        </SidebarMenuButton>
      </SidebarMenuItem></SidebarMenu>
    </SidebarHeader>
    <SidebarContent ref="content">
      <slot name="sidebar" :menu="menu" :active="active" :navigate="follow">
        <SidebarGroup>
          <SidebarMenu>
            <template v-for="item in menu" :key="item.url">
              <Collapsible v-if="item.children" as-child class="group/collapsible" :open="expanded === item.url" @update:open="toggle(item.url, $event)">
                <SidebarMenuItem>
                  <CollapsibleTrigger as-child>
                    <SidebarMenuButton :tooltip="item.title">
                      <component v-if="item.icon" :is="item.icon" /><span>{{ item.title }}</span>
                      <ChevronRight class="ml-auto transition-transform group-data-[state=open]/collapsible:rotate-90" />
                    </SidebarMenuButton>
                  </CollapsibleTrigger>
                  <CollapsibleContent>
                    <SidebarMenuSub>
                      <SidebarMenuSubItem v-for="child in item.children" :key="child.url">
                        <SidebarMenuSubButton as-child :class="[currentLink, child.suffix && 'h-auto min-h-7 flex-wrap gap-y-0 py-1']" :is-active="child.url === active">
                          <a :href="child.url" :aria-current="child.url === active ? 'page' : undefined" @click="follow(child.url, $event)">
                            <span>{{ child.title }}</span>
                            <small v-if="child.suffix" class="ml-auto min-w-0 text-right text-xs font-normal text-muted-foreground wrap-anywhere">{{ child.suffix }}</small>
                          </a>
                        </SidebarMenuSubButton>
                      </SidebarMenuSubItem>
                    </SidebarMenuSub>
                  </CollapsibleContent>
                </SidebarMenuItem>
              </Collapsible>
              <SidebarMenuItem v-else>
                <SidebarMenuButton as-child :class="currentLink" :tooltip="item.title" :is-active="item.url === active">
                  <a :href="item.url" :aria-current="item.url === active ? 'page' : undefined" @click="follow(item.url, $event)">
                    <component v-if="item.icon" :is="item.icon" /><span>{{ item.title }}</span>
                  </a>
                </SidebarMenuButton>
              </SidebarMenuItem>
            </template>
          </SidebarMenu>
        </SidebarGroup>
      </slot>
    </SidebarContent>
    <SidebarFooter v-if="$slots.footer"><slot name="footer" /></SidebarFooter>
    <SidebarRail :aria-label="t('切换侧栏', 'Toggle sidebar')" :title="t('切换侧栏', 'Toggle sidebar')" />
  </Sidebar>
</template>
