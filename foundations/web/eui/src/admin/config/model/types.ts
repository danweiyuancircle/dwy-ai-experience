/**
 * 系统配置类型
 */

/** 字段类型，决定控件 */
export type ConfigValueType = 'string' | 'int' | 'float' | 'bool' | 'enum'

/** 场景列表行 */
export interface ConfigGroupBrief {
  /** 场景 key */
  group_key: string
  /** 中文名 */
  group_title: string
  /** 说明 */
  group_description: string
  /** 作用 */
  group_purpose: string
  /** 使用场景 */
  group_scene: string
  /** 影响范围 */
  group_impact: string
  /** 级别，如 接入/安全/数据 */
  group_level: string
  /** 种类，如 SDK/限流 */
  group_kind: string
  /** 级别排序 */
  level_sort: number
  /** 种类排序 */
  kind_sort: number
  /** 项数 */
  item_count: number
  /** 高级设置。管理端统一列在普通配置之后 */
  group_advanced?: boolean
  /** 保存前再用影响文案确认 */
  confirm_on_save?: boolean
  /** 组内最近一次修改 */
  updated_at?: string
  /** 列表中的当前值，最多 3 条 */
  highlights?: ConfigHighlight[]
}

/** 列表中的一条当前值 */
export interface ConfigHighlight {
  /** 字段中文名 */
  label: string
  /** 已换算的当前值，如 15 分钟 */
  text: string
}

/** 组内一行 */
export interface ConfigFieldRow {
  /** 场景 key */
  group_key: string
  /** 字段名 */
  field_key: string
  /** 中文名 */
  label: string
  /** 说明 */
  help: string
  /** 类型 */
  value_type: ConfigValueType
  /** 当前值 */
  value: unknown
  /** 默认值 */
  default_value: unknown
  /** 数值下限 */
  min_value: number | null
  /** 数值上限 */
  max_value: number | null
  /** 字符串长度上限 */
  max_length: number | null
  /** enum 选项 */
  enum_options: string[] | null
  /** 单位 */
  unit: string
  /** 必填 */
  required: boolean
  /** 组内顺序 */
  sort_order: number
  /** 更新时间 */
  updated_at: string
}

/** 场景详情 */
export interface ConfigGroupDetail {
  /** 场景 key */
  group_key: string
  /** 中文名 */
  group_title: string
  /** 说明 */
  group_description: string
  /** 字段 */
  items: ConfigFieldRow[]
}
