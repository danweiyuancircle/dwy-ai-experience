/**
 * 分段单选的一项。
 * 值必须是非空字符串：空串表示外部清空选中状态。
 */
export interface SegmentedOption {
  /** 按钮文案。示例：``'正常'``。 */
  label: string
  /** 选项值。示例：``'active'``。 */
  value: string
  /**
   * 跟在文案后的计数。
   * 不传则只显示文案。``0`` 也显示。示例：``12``。
   */
  count?: number
}

/** 单选只控制值，不挂载内容面板。 */
export interface ESegmentedProps {
  /** 当前选项值。外部可传空串表示没有匹配项。 */
  modelValue: string
  /** 少量固定选项，值须唯一且非空。 */
  options: SegmentedOption[]
  /** 可见标题。省略时通过 aria-label 或 aria-labelledby 命名。 */
  label?: string
}
