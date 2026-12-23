/** 模型给出的网页引用。描述仅用于预览，作为纯文本展示。 */
export interface Source {
  title: string
  url: string
  description?: string
}

/** 仅允许可解析的 HTTP(S) 来源，避免将模型输出直接作为链接。 */
export function sourceUrl(url: string) {
  if (!URL.canParse(url)) return
  const parsed = new URL(url)
  if (parsed.protocol === 'https:' || parsed.protocol === 'http:') return parsed
}
