/** 纯文本，highlight 从 1 开始，复制保留原文。 */
export interface ECodeBlockProps {
  code: string
  filename?: string
  language?: string
  highlight?: number[]
  lineNumbers?: boolean
  diff?: boolean
  wrap?: boolean
}
