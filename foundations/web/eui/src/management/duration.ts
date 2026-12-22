/** 时长的内部单位键不随界面语言变化，编辑与默认值展示共用换算表。 */
export const DURATION_DIV: Record<string, number> = { 秒: 1, 分钟: 60, 小时: 3600, 天: 86400 }

/** 只升到能整除的最大单位，避免把 90 秒显示为 1.5 分钟。 */
export function pickDurationUnit(seconds: number) {
  if (seconds >= 86400 && seconds % 86400 === 0) return '天'
  if (seconds >= 3600 && seconds % 3600 === 0) return '小时'
  if (seconds >= 60 && seconds % 60 === 0) return '分钟'
  return '秒'
}
