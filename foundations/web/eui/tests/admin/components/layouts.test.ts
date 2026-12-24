import { h } from 'vue'
import { mount } from '@vue/test-utils'
import { describe, expect, it } from 'vitest'
import { ESelect } from '@/index'
import { EAccountSummary, EListToolbar, ESettingsRow } from '../../../src/admin/components'

describe('后台组合布局', () => {
  it('查询只在提交时触发，状态筛选走独立下拉绑定，保留扩展入口', async () => {
    const wrapper = mount(EListToolbar, {
      props: {
        modelValue: '', placeholder: '姓名', maxlength: 32, filter: 'all', filterLabel: '状态',
        options: [{ label: '全部', value: 'all' }, { label: '启用', value: 'active' }],
      },
      slots: { filters: () => h('span', '更多条件') },
    })
    const input = wrapper.get('input')
    expect(wrapper.get('[role=combobox]').element.compareDocumentPosition(input.element) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy()
    await input.setValue('林晨')
    expect(wrapper.emitted('update:modelValue')).toEqual([['林晨']])
    expect(wrapper.emitted('search')).toBeUndefined()
    await input.trigger('keydown', { key: 'Enter' })
    expect(wrapper.emitted('search')).toHaveLength(1)
    wrapper.getComponent(ESelect).vm.$emit('update:modelValue', 'active')
    expect(wrapper.emitted('update:filter')).toEqual([['active']])
    expect(wrapper.text()).toContain('更多条件')
    wrapper.unmount()
  })

  it('纯查询不占用筛选位置', () => {
    const wrapper = mount(EListToolbar, { props: { modelValue: '', placeholder: '名称', maxlength: 64 } })
    expect(wrapper.findComponent(ESelect).exists()).toBe(false)
    wrapper.unmount()
  })

  it('账号摘要展示身份与操作，设置行保留可交互的尾部控件', async () => {
    const profile = mount(EAccountSummary, {
      props: { name: '林晨', description: 'admin@example.com', role: '管理员' },
    })
    expect(profile.text()).toContain('林晨')
    expect(profile.text()).toContain('admin@example.com')
    expect(profile.text()).toContain('管理员')
    let clicks = 0
    const row = mount(ESettingsRow, { props: { label: '显示名称', description: '林晨' },
      slots: { default: () => h('button', { onClick: () => clicks++ }, '修改') } })
    expect(row.text()).toContain('显示名称林晨')
    await row.get('button').trigger('click')
    expect(clicks).toBe(1)
  })
})
