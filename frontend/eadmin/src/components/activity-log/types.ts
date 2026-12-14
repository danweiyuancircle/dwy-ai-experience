/** 只传已获展示权限且完成脱敏的日志，时间由宿主本地化。 */
export interface ActivityEntry {
  id: number | string
  actor: string
  time: string
  action: string
  before?: string
  after?: string
}
/** 按传入顺序展示记录。 */
export interface EActivityLogProps { items: ActivityEntry[] }
