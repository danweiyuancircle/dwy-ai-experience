/**
 * @dwy/admin-shell
 * 管理系统扩展站路由框架：模块装配 + EAdminShell 布局（EAdminLayout）+ 页头/面包屑约定。
 * 发布包名 @dwydev/admin-kit。源码位于 frontend/eadmin。
 * 不并入 eui：本包是应用壳框架，eui 只提供 EAdminLayout 等视觉原语。
 */

export { createAdminShell, collectMenuItems, collectRoutes, normalizeRoutePath, normalizeRoutes } from './create-admin-shell'
export { defineAdminModule } from './define-admin-module'
export { useAdminActiveKey } from './composables/useAdminActiveKey'
export { useAdminBreadcrumb } from './composables/useAdminBreadcrumb'
export { asMenuIcon } from './menu-icon'
export {
  DEFAULT_COLLAPSED_STORAGE_KEY,
  DEFAULT_LOGO_TO,
  DEFAULT_MODULE_ORDER,
  DEFAULT_PAGE_HERO,
} from './model/constants'
export type {
  AdminBreadcrumbItem,
  AdminModule,
  AdminRouteMeta,
  EAdminShellProps,
  CreateAdminShellOptions,
  CreateAdminShellResult,
  MenuIconSource,
} from './model/types'

export { default as EAdminShell } from './components/EAdminShell.vue'
export { default as EAdminPageHero } from './components/EAdminPageHero.vue'
export { default as EAdminBreadcrumb } from './components/EAdminBreadcrumb.vue'
export { default as EAdminPageHeader } from './components/EAdminPageHeader.vue'
