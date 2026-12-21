import { mount } from '@vue/test-utils'
import { expect, it, vi } from 'vitest'
import { EAdvancedFilter, EBatchActionBar, EActivityLog, EWorkspaceSwitcher, EImportWizard, EColumnSettings, EPageTable } from '../../../src/admin/components'

it('筛选草稿应用前不改变查询', async () => {
  const w = mount(EAdvancedFilter, { props: { fields: [{ key: 'name', label: '姓名' }], modelValue: [] } })
  await w.get('[aria-expanded]').trigger('click')
  await w.get('input').setValue('李')
  expect(w.emitted('update:modelValue')).toBeUndefined()
  await w.get('form').trigger('submit')
  expect(w.emitted('update:modelValue')?.[0]).toEqual([[{ field: 'name', operator: 'eq', value: '李' }]])
})

it('无选择隐藏，取消清空', async () => {
  const w = mount(EBatchActionBar, { props: { modelValue: [] } })
  expect(w.text()).toBe('')
  await w.setProps({ modelValue: [1] })
  await w.get('button').trigger('click')
  expect(w.emitted('update:modelValue')?.[0]).toEqual([[]])
})

it('分页壳透传实际行选择', async () => {
  const w = mount(EPageTable, { props: { columns: [{ key: 'name', title: '姓名' }], data: [{ id: 7, name: '李' }], selectable: true, total: 1, page: 1, pageSize: 10 } })
  await w.get('tbody [role="checkbox"]').trigger('click')
  expect(w.emitted('update:selectedKeys')?.[0]).toEqual([[7]])
})

it('列设置入口及操作前后值', () => {
  expect(mount(EColumnSettings, { props: { columns: [{ key: 'id', title: '编号' }] } }).text()).toContain('列设置')
  const log = mount(EActivityLog, { props: { items: [{ id: 1, actor: '李', time: '10:00', action: '修改', before: 'A', after: 'B' }] } })
  expect(log.text()).toMatch(/李.*A.*B/)
})

it('固定列移动到左侧且不修改原始定义', async () => {
  const columns = [{ key: 'id', title: '编号' }, { key: 'name', title: '姓名' }]
  const w = mount(EColumnSettings, { props: { columns }, attachTo: document.body })
  await w.get('button').trigger('click')
  await vi.waitFor(() => expect(document.querySelector('[aria-label="固定姓名"]')).toBeTruthy())
  document.querySelector<HTMLButtonElement>('[aria-label="固定姓名"]')!.click()
  expect(w.emitted('update:modelValue')?.[0]).toEqual([[{ ...columns[1], fixed: 'left' }, columns[0]]])
  expect(columns[1]).not.toHaveProperty('fixed')
  w.unmount()
})

it('工作空间展示当前项', async () => {
  const w = mount(EWorkspaceSwitcher, { props: { options: [{ label: '研发', value: 'dev' }], modelValue: 'dev' } })
  await w.vm.$nextTick()
  await w.vm.$nextTick()
  expect(w.text()).toContain('研发')
})

it('导入未通过校验时禁止提交', () => {
  const w = mount(EImportWizard, { props: { step: 3, ready: false } })
  expect(w.get('[data-submit]').attributes('disabled')).toBeDefined()
})
