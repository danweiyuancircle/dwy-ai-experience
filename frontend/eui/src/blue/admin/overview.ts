import type { OverviewSection as Section } from '../../admin/components/data-overview/types'

/** Blue 概览按容器宽度收缩，支持四项并排的业务汇总。 */
export interface OverviewSection extends Omit<Section, 'columns'> {
  columns?: 2 | 3 | 4 | 5
}
