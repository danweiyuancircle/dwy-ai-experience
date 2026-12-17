/**
 * 控制台公告管理类型
 */

/** 公告级别 */
export type AnnouncementLevel = 'info' | 'warning' | 'maintenance'

/** 管理端公告行 */
export interface AdminAnnouncement {
  /** 对外 uuid */
  uuid: string
  /** 标题 */
  title: string
  /** 正文 */
  content: string
  /** 级别 */
  level: AnnouncementLevel
  /** 生效时间 */
  published_at: string
  /** 过期时间 */
  expired_at: string
  /** 是否上架 */
  is_active: boolean
  /** 创建时间 */
  created_at: string
}

/** 创建 / 更新入参 */
export interface AnnouncementPayload {
  /** 标题，长度 [1, 100] */
  title: string
  /** 正文，长度 [1, 5000] */
  content: string
  /** 级别 */
  level: AnnouncementLevel
  /** 生效时间 ISO */
  published_at: string
  /** 过期时间 ISO */
  expired_at: string
}
