/**
 * 数据概览页的注入数据。
 * 页面把数字格式化好再传进来，组件只排版。
 */
import type { Component } from 'vue'

/** 主值旁的对照项或分隔线下的明细，由宿主格式化。 */
interface MetricValue {
  title: string
  value: string | number
}

/** 一张指标。 */
export interface OverviewMetric {
  /** 指标名。示例：``'今日注册'``。 */
  title: string
  /** 已格式化的值。示例：``128`` 或 ``'¥99.00'``。 */
  value: string | number
  /** 点击跳转。不传则不可点。示例：``'/admin/users'``。 */
  to?: string
  /** 主值说明。省略时仅显示标题和主值。 */
  label?: string
  /** 主值后的单位或总量，如 / 1 GB。 */
  suffix?: string
  /** 右侧对照项。 */
  comparison?: MetricValue
  /** 辅助指标按行排列，每行两项。 */
  details?: readonly MetricValue[]
  /** 已用百分比，范围 0 到 100。 */
  progress?: number
  /** 标题左侧图标。 */
  icon?: Component
}

/** 带标题的一组指标。 */
export interface OverviewSection {
  /** 分组名。示例：``'用户'``。 */
  title: string
  /**
   * 这一组在宽屏上的列数。
   * 枚举 ``{2, 3, 4, 5}``，默认 ``3``。
   */
  columns?: 2 | 3 | 4 | 5
  /** 组内指标，按数组顺序从左到右。 */
  metrics: OverviewMetric[]
}

/** 概览底部的快捷入口。 */
export interface OverviewLink {
  /** 入口标题。示例：``'API Key'``。 */
  title: string
  /** 一行说明。示例：``'创建或管理密钥'``。 */
  description: string
  /** 点击跳转。示例：``'/keys'``。 */
  to: string
  /** 左上角图标。不传则只留箭头。 */
  icon?: Component
}
