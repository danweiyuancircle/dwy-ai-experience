/** 使用正式 EUI 表格与分页，验证可见行、单元格插槽及翻页。 */
import { ETable } from '@/components/table'
import { mount } from '@vue/test-utils'
import { describe, expect, it } from 'vitest'
import { EPageTable } from '../../../../src/admin/components'

describe('EPageTable 正式 EUI 交互', () => {
  it('受控排序只更新表头并通知调用方，保留服务端行序', async () => {
    const wrapper = mount(EPageTable, {
      props: { columns: [{ key: 'id', title: '编号', sortable: true }], data: [{ id: 2 }, { id: 1 }],
        sortState: { key: 'id', order: 'asc' } },
    })
    expect(wrapper.get('th').attributes('aria-sort')).toBe('ascending')
    await wrapper.get('th button').trigger('click')
    expect(wrapper.emitted('sort')).toEqual([['id', 'desc']])
    expect(wrapper.get('tbody tr').text()).toBe('2')
    await wrapper.setProps({ sortState: { key: 'id', order: 'desc' } })
    expect(wrapper.get('th').attributes('aria-sort')).toBe('descending')
    wrapper.unmount()
  })

  it('透传表头文字、行名称、禁用状态和当前页选择', async () => {
    const wrapper = mount(EPageTable, {
      props: { columns: [{ key: 'id', title: '编号' }], data: [{ id: 1 }], selectable: true,
        selectAllLabel: '全部', selectionDisabled: true, rowSelectionLabel: row => '选择用户 ' + row.id },
    })
    expect(wrapper.get('th').text()).toBe('全部')
    expect(wrapper.get('tbody label').attributes('aria-label')).toBe('选择用户 1')
    expect(wrapper.findAll('[role="checkbox"]:disabled')).toHaveLength(2)
    await wrapper.setProps({ selectionDisabled: false })
    await wrapper.get('th [role="checkbox"]').trigger('click')
    expect(wrapper.emitted('update:selectedKeys')).toEqual([[[1]]])
  })

  it('页码、每页数量或筛选结果变化后从首行阅读，保留横向位置', async () => {
    const wrapper = mount(EPageTable, {
      props: { columns: [{ key: 'id', title: '编号' }], data: [{ id: 1 }], page: 1, pageSize: 20 },
    })
    const scroller = wrapper.get('[data-slot="table-container"]').element
    scroller.scrollLeft = 50
    for (const patch of [{ page: 2 }, { pageSize: 50 }, { data: [{ id: 3 }] }]) {
      scroller.scrollTop = 350
      await wrapper.setProps(patch)
      expect(scroller.scrollTop).toBe(0)
      expect(scroller.scrollLeft).toBe(50)
    }
    wrapper.unmount()
  })

  it('默认横滑，仅在显式选择时传递堆叠模式', async () => {
    const wrapper = mount(EPageTable, {
      props: { columns: [{ key: 'name', title: '名称' }], data: [{ id: 1, name: '基础版' }] },
    })
    const table = wrapper.getComponent(ETable)
    expect(table.props('mobileLayout')).toBe('scroll')
    await wrapper.setProps({ mobileLayout: 'stack' })
    expect(table.props('mobileLayout')).toBe('stack')
    expect(wrapper.get('.paged-table-body').classes()).toContain('max-md:border-0')
    wrapper.unmount()
  })

  it('区分无记录、筛选无结果和加载中', async () => {
    const wrapper = mount(EPageTable, { props: { data: [] } })
    expect(wrapper.text()).toContain('暂无数据')
    await wrapper.setProps({ filtered: true })
    expect(wrapper.text()).toContain('没有匹配的记录')
    await wrapper.setProps({ loading: true })
    expect(wrapper.text()).not.toContain('没有匹配的记录')
  })

  it('展示当前行并从真实分页按钮提交下一页', async () => {
    const wrapper = mount(EPageTable, {
      props: { columns: [{ key: 'name', title: '姓名' }], data: [{ id: 1, name: 'alice' }], page: 1, pageSize: 20, total: 60 },
      slots: { 'cell-name': '<strong>账户 alice</strong>' },
    })
    expect(wrapper.get('table').text()).toContain('账户 alice')
    const secondPage = wrapper.findAll('button').find((button) => button.text() === '2')
    expect(secondPage).toBeDefined()
    await secondPage!.trigger('click')
    expect(wrapper.emitted('update:page')).toEqual([[2]])
    wrapper.unmount()
  })

  it('真实横向溢出时提供提示和键盘滚动区，固定操作列保持透传', async () => {
    const wrapper = mount(EPageTable, {
      props: { columns: [{ key: 'name', title: '姓名' }, { key: 'action', title: '操作', width: 80, fixed: 'right' }], data: [{ id: 1, name: 'alice' }] },
      slots: { 'cell-action': '<button>详情</button>' },
    })
    const scroller = wrapper.get('[data-slot="table-container"]')
    expect(wrapper.find('[data-slot="table-scroll-hint"]').exists()).toBe(false)
    Object.defineProperties(scroller.element, {
      clientWidth: { value: 300, configurable: true },
      scrollWidth: { value: 900, configurable: true },
    })
    window.dispatchEvent(new Event('resize'))
    await wrapper.vm.$nextTick()
    expect(wrapper.get('[data-slot="table-scroll-hint"]').text()).toContain('左右滑动')
    expect(scroller.attributes('tabindex')).toBe('0')
    expect(scroller.attributes('aria-describedby')).toBe(wrapper.get('[data-slot="table-scroll-hint"]').attributes('id'))
    expect(wrapper.get('td:last-child').attributes('style')).toContain('right: 0px')
    wrapper.unmount()
  })
})
