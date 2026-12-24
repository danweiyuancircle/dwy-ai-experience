<script setup lang="ts">
import { computed } from 'vue'
import { Check, ChevronsUpDown, LogOut, UserRound } from 'lucide-vue-next'
import { useBlueLocale } from './locale'
import EAvatar from './EAvatar.vue'
import { SidebarMenu, SidebarMenuButton, SidebarMenuItem, useSidebar } from '../ui/sidebar'
import {
  DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuLabel,
  DropdownMenuRadioGroup, DropdownMenuRadioItem, DropdownMenuSeparator, DropdownMenuTrigger,
} from '../ui/dropdown-menu'

/** 用于 EAdminLayout 的 footer。roles 只传已授权身份，currentRole 对应其中的唯一 value。 */
const props = defineProps<{
  name: string
  email?: string
  avatar?: string
  roles: readonly { value: string; label: string }[]
  currentRole: string
}>()
/** 仅发送操作意图。身份变更、路由和会话注销由宿主完成。 */
const emit = defineEmits<{ switchRole: [role: string]; settings: []; logout: [] }>()
const { t } = useBlueLocale()
const { isMobile, setOpenMobile } = useSidebar()
const current = computed(() => props.roles.find(role => role.value === props.currentRole))
function switchRole(value: string) {
  if (value === props.currentRole) return
  setOpenMobile(false)
  emit('switchRole', value)
}
</script>

<template>
  <SidebarMenu>
    <SidebarMenuItem>
      <DropdownMenu>
        <DropdownMenuTrigger as-child>
          <SidebarMenuButton size="lg" type="button" :aria-label="t('账户菜单', 'Account menu') + ' · ' + name">
            <EAvatar :src="avatar" :fallback="name.slice(0, 1)" class="rounded-lg" />
            <span class="grid min-w-0 flex-1 text-left leading-tight group-data-[collapsible=icon]:hidden">
              <span class="truncate font-medium">{{ name }}</span>
              <span class="truncate text-xs text-muted-foreground">{{ current?.label }}</span>
            </span>
            <ChevronsUpDown class="ml-auto group-data-[collapsible=icon]:hidden" />
          </SidebarMenuButton>
        </DropdownMenuTrigger>
        <DropdownMenuContent :side="isMobile ? 'top' : 'right'" align="end" :side-offset="isMobile ? 6 : 12"
          class="w-60 max-w-[calc(100vw-1rem)] rounded-lg">
          <DropdownMenuLabel class="grid gap-0.5">
            <span class="truncate">{{ name }}</span>
            <span v-if="email" class="truncate text-xs font-normal text-muted-foreground">{{ email }}</span>
          </DropdownMenuLabel>
          <template v-if="roles.length > 1">
            <DropdownMenuSeparator />
            <DropdownMenuLabel class="text-xs text-muted-foreground">{{ t('切换身份', 'Switch role') }}</DropdownMenuLabel>
            <DropdownMenuRadioGroup :model-value="currentRole" :aria-label="t('切换身份', 'Switch role')">
              <DropdownMenuRadioItem v-for="role in roles" :key="role.value" :value="role.value" @select="switchRole(role.value)">
                <template #indicator-icon><Check /></template>
                <span class="truncate">{{ role.label }}</span>
              </DropdownMenuRadioItem>
            </DropdownMenuRadioGroup>
          </template>
          <DropdownMenuSeparator />
          <DropdownMenuItem @select="setOpenMobile(false); emit('settings')"><UserRound />{{ t('个人设置', 'Personal settings') }}</DropdownMenuItem>
          <DropdownMenuSeparator />
          <DropdownMenuItem @select="setOpenMobile(false); emit('logout')"><LogOut />{{ t('退出登录', 'Log out') }}</DropdownMenuItem>
        </DropdownMenuContent>
      </DropdownMenu>
    </SidebarMenuItem>
  </SidebarMenu>
</template>
