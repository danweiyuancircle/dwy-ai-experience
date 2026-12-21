import { test } from 'node:test'
import assert from 'node:assert/strict'
import { initialPacks, saleFen, savePack, matchingPacks } from './traffic-packs.ts'

test('默认两档上架，关键词和上下架状态共同筛选，不污染下一次预览', () => {
  const packs = initialPacks()
  assert.deepEqual(matchingPacks(packs, '', 'active').map(row => row.price), [19, 129])
  assert.deepEqual(matchingPacks(packs, ' 专业 ', 'active').map(row => row.size), [100])
  assert.equal(matchingPacks(packs, '专业', 'inactive').length, 0)
  packs[0].active = false
  assert.equal(initialPacks()[0].active, true)
})

test('优惠含截止日，单档可覆盖全场或不打折，关停后恢复原价，实付最低一分', () => {
  const promo = { enabled: true, discount: 7.5, start: '2026-01-01', end: '2026-01-02' }
  const [pack] = initialPacks()
  assert.equal(saleFen(pack, promo, promo.start), 1425)
  assert.equal(saleFen(pack, promo, promo.end), 1425)
  assert.equal(saleFen(pack, promo, '2026-01-03'), 1900)
  assert.equal(saleFen({ ...pack, discount: 8 }, promo, promo.start), 1520)
  assert.equal(saleFen({ ...pack, discount: 10 }, promo, promo.start), 1900)
  assert.equal(saleFen({ ...pack, price: 0.01, discount: 1 }, promo, promo.start), 1)
  assert.equal(saleFen(pack, { ...promo, enabled: false }, promo.start), 1900)
})

test('新增与修改保留唯一常买，重名和无效价格不写入', () => {
  const packs = initialPacks()
  const draft = { ...packs[0], id: 4, featured: true, name: ' 新档 ', sort: 0 }
  assert.equal(savePack(packs, { ...draft, name: packs[0].name }), '流量包名称已存在')
  assert.equal(savePack(packs, { ...draft, price: 1.001 }), '价格须为 0.01 至 1000000 元，最多两位小数')
  assert.equal(packs.length, 3)
  assert.equal(savePack(packs, draft), undefined)
  assert.equal(packs.length, 4)
  assert.equal(packs[0].name, '新档')
  assert.equal(packs.filter(row => row.featured).length, 1)
  assert.equal(savePack(packs, { ...draft, name: '修改后' }), undefined)
  assert.equal(packs.length, 4)
  assert.equal(packs[0].name, '修改后')
})
