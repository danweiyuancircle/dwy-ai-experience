import type { AdminAnnouncement, AnnouncementPayload } from './model/types'

export { default as EAnnouncementManager } from './page/EAnnouncementManager.vue'
export type * from './model/types'

/** 管理接口由宿主鉴权,下架可恢复,删除不可恢复。 */
export interface AnnouncementAdminApi {
  fetchAnnouncements(params: {page: number; page_size: number}): Promise<{data: {items: AdminAnnouncement[]; total: number; page: number}}>
  createAnnouncement(body: AnnouncementPayload): Promise<unknown>
  updateAnnouncement(uuid: string, body: Partial<AnnouncementPayload> & { is_active?: boolean }): Promise<unknown>
  deactivateAnnouncement(uuid: string): Promise<unknown>
  deleteAnnouncement(uuid: string): Promise<unknown>
}
