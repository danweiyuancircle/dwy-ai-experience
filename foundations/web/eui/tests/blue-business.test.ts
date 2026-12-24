import { it, expect } from 'vitest'
import { mount, flushPromises } from '@vue/test-utils'
import { h, nextTick, ref } from 'vue'
import { EButton, useMessageBox } from '../src/core'
import { ERecordActions } from '../src/admin/components'

it('行操作动态补位，条件变化不留下隐藏按钮或空位', async () => {
  const trial = ref(true)
  const free = ref(true)
  const wrapper = mount(ERecordActions, {
    slots: { default: ({ button }) => [
      h(EButton, button, () => '查看'),
      trial.value && h(EButton, button, () => '试用'),
      free.value && h(EButton, button, () => '免费'),
    ] },
  })
  const labels = () => wrapper.findAll('button').map(b => b.text())
  expect(labels()).toEqual(['查看', '试用', '免费'])
  expect(wrapper.get('button').attributes('data-variant')).toBe('link')
  trial.value = false
  await nextTick()
  expect(labels()).toEqual(['查看', '免费'])
  free.value = false
  await nextTick()
  expect(labels()).toEqual(['查看'])
  trial.value = true
  await nextTick()
  expect(labels()).toEqual(['查看', '试用'])
  wrapper.unmount()
})

it('行内条件全部不满足时只显示占位符', () => {
  const wrapper = mount(ERecordActions, { slots: { default: '<button v-if="false">试用</button>' } })
  expect(wrapper.text()).toBe('—')
  expect(wrapper.find('button').exists()).toBe(false)
  wrapper.unmount()
})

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
    expect(trigger.text()).toBe('更多')
    expect(trigger.attributes('data-variant')).toBe('link')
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

it('更多菜单中的明细保留原始链接', async () => {
  const wrapper = mount(ERecordActions, {
    attachTo: document.body,
    props: { items: [{ key: 'usage', label: '流量明细', href: '#/admin/users/1/usage' }] },
  })
  try {
    await wrapper.get('button').trigger('keydown', { key: 'Enter' })
    await flushPromises()
    expect(document.querySelector('a[role="menuitem"]')?.getAttribute('href')).toBe('#/admin/users/1/usage')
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
