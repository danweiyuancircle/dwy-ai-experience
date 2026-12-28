import { expect, it } from 'vitest'
import { ref } from 'vue'
import { useLocalList } from '../../../src/admin/composables'

it('全量数据先查询再分页，变更页长和查询回首页，最后一页删除后收回页码', () => {
  const rows = ref(['API', 'SDK', 'SDK 2'])
  const { table, keyword, search } = useLocalList(rows, row => row)
  table.value['onUpdate:pageSize'](2)
  table.value['onUpdate:page'](2)
  keyword.value = ' sdk '
  expect(table.value.data).toEqual(['SDK 2'])
  search()
  expect(table.value).toMatchObject({ total: 2, page: 1, data: ['SDK', 'SDK 2'] })
  table.value['onUpdate:pageSize'](1)
  table.value['onUpdate:page'](2)
  rows.value.pop()
  expect(table.value.page).toBe(1)
  rows.value.push('SDK 3')
  expect(table.value.page).toBe(1)
  table.value['onUpdate:page'](2)
  table.value['onUpdate:pageSize'](2)
  expect(table.value.page).toBe(1)
})
