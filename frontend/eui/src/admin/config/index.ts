import type { ConfigGroupBrief, ConfigGroupDetail } from './model/types'

export { default as EConfigCenterPage } from './page/EConfigCenterPage.vue'
export type * from './model/types'

/** 使用宿主的认证与错误处理,保存时只传入本次修改的字段。 */
export interface ConfigCenterApi {
  fetchConfigGroups(): Promise<{ data: { items: ConfigGroupBrief[] } }>
  fetchConfigGroup(key: string): Promise<{ data: ConfigGroupDetail }>
  updateConfigGroup(key: string, changes: { field_key: string; value: unknown }[]): Promise<unknown>
}
