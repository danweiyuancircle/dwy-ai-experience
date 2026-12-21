/** 多行纯文本，按容器实际宽度折叠。 */
export interface EExpandableTextProps {
  /** 原文，保留显式换行。更换原文时自动收起。 */
  text: string
  /** 收起时最多显示的行数，正整数，默认 2。 */
  rows?: number
}
