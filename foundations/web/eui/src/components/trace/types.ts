/** 更新时保持 id 稳定，耗时由调用方格式化。 */
export interface TraceItem {
  id: string | number
  title: string
  status: 'pending' | 'running' | 'success' | 'warning' | 'error'
  duration?: string
  detail?: string
}
/** 执行步骤，detail 插槽替换详情。 */
export interface ETraceProps { items: TraceItem[] }
