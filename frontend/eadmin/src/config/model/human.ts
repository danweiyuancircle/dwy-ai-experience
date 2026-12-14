/**
 * 配置中心的业务字段语义判断。
 * 字节双向换算已收口到 同目录的 bytes,此处只留配置中心专属语义。
 */

/**
 * 该行是否按体积填。
 * 预览库曾把 unit 留空，单靠「字节」会漏；`*_bytes` 是 seed 体积字段约定。
 * 「字节/行」是单行系数，仍填小整数。
 */
/**
 * 秒数收成整天、整小时、整分钟。不能整除就保持秒。
 * @param seconds 秒。示例：``900``。
 * @returns 展示文案。示例：``"15 分钟"``。
 */
export function formatDuration(seconds: number): string {
  if (seconds >= 86400 && seconds % 86400 === 0) return `${seconds / 86400} 天`
  if (seconds >= 3600 && seconds % 3600 === 0) return `${seconds / 3600} 小时`
  if (seconds >= 60 && seconds % 60 === 0) return `${seconds / 60} 分钟`
  return `${seconds} 秒`
}

export function isByteVolumeField(unit: string, fieldKey = ''): boolean {
  if (unit === '字节/行') return false
  if (unit === '字节') return true
  return fieldKey.endsWith('_bytes')
}
