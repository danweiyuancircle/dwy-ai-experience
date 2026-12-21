/** 演示目录。价格以元输入，折数 0 表示跟随全场，10 表示不打折。 */
export interface TrafficPack {
  id: number
  name: string
  size: number
  price: number
  sort: number
  discount: number
  featured: boolean
  active: boolean
}

/** 起止日均包含当天，空日期表示不限。 */
export interface PackPromotion {
  enabled: boolean
  discount: number
  start: string
  end: string
}

/** 每次挂载都获得独立副本。 */
export function initialPacks(): TrafficPack[] {
  return [
    { id: 1, name: '基础扩容包', size: 10, price: 19, sort: 10, discount: 0, featured: true, active: true },
    { id: 2, name: '专业扩容包', size: 100, price: 129, sort: 20, discount: 0, featured: false, active: true },
    { id: 3, name: '体验扩容包', size: 1, price: 3, sort: 30, discount: 10, featured: false, active: false },
  ]
}

/** 根据名称和上架状态查询，不改变目录顺序。 */
export function matchingPacks(packs: TrafficPack[], query: string, status: string) {
  const term = query.trim().toLowerCase()
  return packs.filter(row => row.name.toLowerCase().includes(term) &&
    (status === 'all' || row.active === (status === 'active')))
}

/** 以整数分计算当日售价，折后不足一分时按一分展示。 */
export function saleFen(pack: TrafficPack, promo: PackPromotion, today: string) {
  const fen = Math.round(pack.price * 100)
  if (!promo.enabled || today < promo.start || (promo.end && today > promo.end)) return fen
  const rate = Math.round((pack.discount || promo.discount) * 100)
  return Math.max(1, Math.round(fen * rate / 1000))
}

function inRange(value: number, max: number) {
  return value >= 0.01 && value <= max && Number(value.toFixed(2)) === value
}

/** 通过校验后才替换目录项。调用方负责确认常买标记的转移。 */
export function savePack(rows: TrafficPack[], draft: TrafficPack) {
  const name = draft.name.trim()
  if (!name || name.length > 50) return '请输入 1 至 50 字的流量包名称'
  if (rows.some(row => row.id !== draft.id && row.name === name)) return '流量包名称已存在'
  if (!inRange(draft.size, 1024)) return '流量须为 0.01 至 1024 GB，最多两位小数'
  if (!inRange(draft.price, 1000000)) return '价格须为 0.01 至 1000000 元，最多两位小数'
  if (!Number.isInteger(draft.sort) || draft.sort < 0 || draft.sort > 10000) return '排序须为 0 至 10000 的整数'
  if (draft.discount !== 0 && !(draft.discount >= 1 && inRange(draft.discount, 10))) return '折数须为 1 至 10，最多两位小数'
  if (draft.featured) for (const row of rows) row.featured = false
  const index = rows.findIndex(row => row.id === draft.id)
  const pack = { ...draft, name }
  if (index < 0) rows.push(pack)
  else rows[index] = pack
  rows.sort((a, b) => a.sort - b.sort)
}
