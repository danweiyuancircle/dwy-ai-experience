/** 编辑容量时按二进制单位换算。 */
export type ByteUnit = 'B' | 'KB' | 'MB' | 'GB'

/** 各单位对应字节数(1024 进制,与 formatBytes 一致) */
export const BYTE_DIV: Record<ByteUnit, number> = {
  B: 1,
  KB: 1024,
  MB: 1024 ** 2,
  GB: 1024 ** 3,
}

/** 单位下拉,value 不能空串(ESelect/reka-ui 约束) */
export const BYTE_UNIT_OPTIONS = [
  { label: 'B', value: 'B' },
  { label: 'KB', value: 'KB' },
  { label: 'MB', value: 'MB' },
  { label: 'GB', value: 'GB' },
]

/**
 * 选一个能整除、又尽量大的单位,避免 524288000 这种数。
 * @param bytes 字节数。取值 ``[0, ∞)``。示例:``524288000``。
 * @returns 单位。枚举 ``{'B','KB','MB','GB'}``。示例:``'MB'``。
 */
export function pickByteUnit(bytes: number): ByteUnit {
  if (bytes >= BYTE_DIV.GB && bytes % BYTE_DIV.GB === 0) return 'GB'
  if (bytes >= BYTE_DIV.MB && bytes % BYTE_DIV.MB === 0) return 'MB'
  if (bytes >= BYTE_DIV.KB && bytes % BYTE_DIV.KB === 0) return 'KB'
  if (bytes >= BYTE_DIV.GB) return 'GB'
  if (bytes >= BYTE_DIV.MB) return 'MB'
  if (bytes >= BYTE_DIV.KB) return 'KB'
  return 'B'
}

/**
 * 字节 → 指定单位下的数字(编辑向换算,与展示向 formatBytes 互补)。
 * @param bytes 字节。示例:``524288000``。
 * @param unit 单位。示例:``'MB'``。
 * @returns 该单位下的数值。示例:``500``。
 */
export function bytesToHuman(bytes: number, unit: ByteUnit): number {
  return bytes / BYTE_DIV[unit]
}

/**
 * 人类数字 → 字节,四舍五入到整数。
 * @param amount 输入框数字。示例:``500``。
 * @param unit 单位。示例:``'MB'``。
 * @returns 字节数。示例:``524288000``。
 */
export function humanToBytes(amount: number, unit: ByteUnit): number {
  return Math.round(amount * BYTE_DIV[unit])
}

/**
 * 展示用:500 MB、10 GB(整数不带小数,非整数保留两位内有效位)。
 * @param bytes 字节。示例:``524288000``。
 * @returns 形如 ``"500 MB"`` 的字符串。示例:``"500 MB"``。
 */
export function formatByteValue(bytes: number): string {
  const unit = pickByteUnit(bytes)
  const amount = bytesToHuman(bytes, unit)
  const text = Number.isInteger(amount) ? String(amount) : amount.toFixed(2).replace(/\.?0+$/, '')
  return `${text} ${unit}`
}
