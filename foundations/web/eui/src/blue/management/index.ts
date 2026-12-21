/** Cloud 运营组件，网络接口及权限判断由宿主提供。 */
export { default as EConfigCenterPage } from './EConfigCenterPage.vue'
export { default as EConfigFieldControl } from './EConfigFieldControl.vue'
export { default as EAnnouncementManager } from './EAnnouncementManager.vue'
export type { ConfigCenterApi } from '../../admin/config'
export type { AnnouncementAdminApi } from '../../admin/announcements'
export type { AdminAnnouncement, AnnouncementPayload, AnnouncementLevel } from '../../admin/announcements/model/types'
export type { ConfigFieldRow, ConfigGroupBrief, ConfigGroupDetail } from '../../admin/config/model/types'
export type { ConfigFieldSpec } from '../../admin/components/config-field/types'
