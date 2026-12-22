import { it, expect } from 'vitest'
import { mount, flushPromises } from '@vue/test-utils'
import { nextTick } from 'vue'
import { useMessageBox } from '../src/core'
import { ERecordActions } from '../src/admin/blocks'

it('无操作不渲染，仅有常用操作时不生成菜单', () => {
  expect(mount(ERecordActions, { props: { items: [] } }).element.nodeType).toBe(Node.COMMENT_NODE)
  const wrapper = mount(ERecordActions, { slots: { default: '<button>查看</button>' } })
  expect(wrapper.findAll('button')).toHaveLength(1)
  expect(wrapper.get('button').text()).toBe('查看')
})

it('行菜单保留常用操作，键盘打开后选择传出 key，加载期间禁用', async () => {
  const wrapper = mount(ERecordActions, {
    attachTo: document.body,
    props: { items: [{ key: 'edit', label: '编辑' }], ariaLabel: '操作公告 A' },
    slots: { default: '<button>查看</button>' },
  })
  try {
    expect(wrapper.findAll('button')).toHaveLength(2)
    const trigger = wrapper.get('[aria-label="操作公告 A"]')
    await trigger.trigger('keydown', { key: 'Enter' })
    await flushPromises()
    const item = document.querySelector<HTMLElement>('[role="menuitem"]')!
    expect(item.textContent).toContain('编辑')
    item.click()
    await flushPromises()
    expect(wrapper.emitted('select')).toEqual([['edit']])
    await wrapper.setProps({ loading: true })
    expect(trigger.attributes('disabled')).toBeDefined()
    expect(wrapper.attributes('inert')).toBeDefined()
    await wrapper.setProps({ loading: false, disabled: true })
    expect(trigger.attributes('disabled')).toBeDefined()
    await wrapper.setProps({ disabled: false, items: [] })
    expect(wrapper.findAll('button')).toHaveLength(1)
  } finally {
    wrapper.unmount()
  }
})

it('取消确认后清理传送内容，避免误执行操作', async () => {
  const result = useMessageBox().confirm('删除记录？', '确认')
  await nextTick()
  await nextTick()
  document.querySelector<HTMLButtonElement>('.eui-msgbox-cancel')!.click()
  expect(await result).toBe('cancel')
  expect(document.querySelector('.eui-msgbox-confirm')).toBeNull()
})
