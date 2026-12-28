import { computed, ref, watch, type Ref } from 'vue'
import { DEFAULT_LIST_PAGE_SIZE } from '../components/paged-table/pageSizes'

/**
 * 仅用于一次返回完整列表的接口。table 直接绑定 EPageTable，keyword 和 search 交给 EListToolbar。
 * 匹配文本由页面按可见字段提供，服务端分页的数据不可再次切片。
 */
export function useLocalList<Row>(rows: Readonly<Ref<readonly Row[]>>, text: (row: Row) => string) {
  const keyword = ref('')
  const query = ref('')
  const page = ref(1)
  const pageSize = ref<number>(DEFAULT_LIST_PAGE_SIZE)
  const matches = computed(() => query.value
    ? rows.value.filter(row => text(row).toLowerCase().includes(query.value))
    : rows.value)

  function search() {
    page.value = 1
    query.value = keyword.value.trim().toLowerCase()
  }
  // 删除末行或刷新数据后不能停留在空页。
  watch(() => matches.value.length, total => {
    page.value = Math.min(page.value, Math.max(1, Math.ceil(total / pageSize.value)))
  }, { flush: 'sync' })

  const table = computed(() => {
    const start = (page.value - 1) * pageSize.value
    return {
      data: matches.value.slice(start, start + pageSize.value),
      total: matches.value.length,
      filtered: Boolean(query.value),
      page: page.value,
      pageSize: pageSize.value,
      'onUpdate:page': (value: number) => { page.value = value },
      'onUpdate:pageSize': (value: number) => {
        page.value = 1
        pageSize.value = value
      },
    }
  })
  return { table, keyword, search }
}
